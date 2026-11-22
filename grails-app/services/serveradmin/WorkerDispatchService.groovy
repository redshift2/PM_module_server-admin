package serveradmin

import grails.gorm.transactions.Transactional
import groovy.json.JsonSlurper
import java.nio.file.*
import java.security.MessageDigest

@Transactional
class WorkerDispatchService {
    def grailsApplication
    ServerEventReturnFilterService serverEventReturnFilterService
    static long maxResultSize() {
        String value = System.getenv('SERVER_ADMIN_MAX_RESULT_SIZE') ?: '4294967296'
        try { return Long.parseLong(value) }
        catch (NumberFormatException ex) { throw new IllegalStateException('Invalid SERVER_ADMIN_MAX_RESULT_SIZE', ex) }
    }

    private boolean matches(RemoteWorker worker, String type) {
        def caps = new JsonSlurper().parseText(worker.capabilities ?: '[]')
        if (!(caps instanceof Collection)) return false
        if (caps.contains('ALL_JOBS') || caps.contains(type)) return true
        // FREECAD is the broad capability advertised by older FreeCAD workers.
        return caps.contains('FREECAD') && type in ['CAD_TO_GLB', 'CAD_TO_X3D', 'CAD_TO_STEP', 'CAD_PROPERTIES']
    }

    /**
     * Recover abandoned assignments before selecting the next job.
     * Never reclaim a live worker's job just because its heartbeat is delayed;
     * the job lease itself must expire. A late result is rejected by owned().
     */
    int recoverExpiredJobs(Date now = new Date()) {
        int recovered = 0
        for (ServerJob job : ServerJob.findAllByStatusInListAndLeaseUntilLessThan(
                ['ASSIGNED', 'RUNNING', 'UPLOADING_RESULTS'], now)) {
            String previousWorker = job.assignedWorkerId
            job.status = 'QUEUED'
            job.assignedWorkerId = null
            job.assignedScriptId = null
            job.leaseUntil = null
            job.startedAt = null
            job.completedAt = null
            job.progressPercent = 0
            job.resultMessage = ('Requeued after expired worker lease' +
                (previousWorker ? ' (' + previousWorker + ')' : '')).take(2000)
            job.save(failOnError:true, flush:true)
            recovered++
            log.warn("Recovered expired job ${job.id} from worker ${previousWorker}")
        }
        return recovered
    }

    /** Serialized claiming prevents two concurrent polls on this server instance
     * from assigning the same job. For multi-instance deployment, use DB locking. */
    synchronized Map claim(RemoteWorker worker) {
        if (worker.status != 'APPROVED') throw new SecurityException('Not approved')
        Date now = new Date()
        recoverExpiredJobs(now)
        int active = ServerJob.countByAssignedWorkerIdAndStatusInList(worker.workerId,
                ['ASSIGNED','RUNNING','UPLOADING_RESULTS'])
        if (active >= worker.maxConcurrentJobs) return [job:null]
        for (ServerJob job : ServerJob.findAllByStatus('QUEUED',
                [sort:'dateCreated',order:'asc',max:200])) {
            if (!matches(worker, job.jobType)) continue
            WorkerScript script = null
            try {
                def jobParams = new JsonSlurper().parseText(job.parametersJson ?: '{}')
                if (jobParams.scriptId != null) {
                    script = WorkerScript.get(Long.valueOf(jobParams.scriptId.toString()))
                    if (!script || !script.enabled || script.jobType != job.jobType) continue
                }
            } catch (Exception ex) {
                log.warn("Invalid job parameters for job ${job.id}", ex)
                continue
            }
            if (script == null) script = WorkerScript.findByJobTypeAndEnabled(job.jobType, true,
                    [sort:'dateCreated', order:'desc'])
            if (!script || !job.packageFileName) continue
            job.assignedWorkerId = worker.workerId
            job.assignedScriptId = script.id
            job.status = 'ASSIGNED'
            job.startedAt = now
            job.leaseUntil = new Date(now.time + 30L*60L*1000L)
            job.save(failOnError:true, flush:true)
            log.info("Assigned job ${job.id} (${job.jobType}) to worker ${worker.workerName} (${worker.workerId})")
            return [job:[id:job.id, jobType:job.jobType, scriptId:script.id,
                scriptSha256:script.sha256, scriptVersion:script.scriptVersion,
                scriptName:script.name, leaseSeconds:1800]]
        }
        [job:null]
    }

    ServerJob owned(RemoteWorker worker, Long id) {
        ServerJob j = ServerJob.get(id)
        if (!j || j.assignedWorkerId != worker.workerId || !(j.status in ['ASSIGNED','RUNNING','UPLOADING_RESULTS']))
            throw new SecurityException('Job not assigned to worker')
        if (!j.leaseUntil || j.leaseUntil.before(new Date())) throw new SecurityException('Lease expired')
        j
    }

    Path input(ServerJob job) {
        String root = System.getenv('SERVER_ADMIN_JOB_STORAGE')
        if (!root) throw new IllegalStateException('Job storage not configured')
        Path path = Paths.get(root).toAbsolutePath().normalize().resolve(job.packageFileName ?: '').normalize()
        if (!path.startsWith(Paths.get(root).toAbsolutePath().normalize()) || !Files.isRegularFile(path)) throw new IllegalArgumentException('Input unavailable')
        path
    }

    Path script(ServerJob job) {
        WorkerScript ws = WorkerScript.get(job.assignedScriptId)
        if (!ws) throw new IllegalArgumentException('Script unavailable')
        String root = System.getenv('SERVER_ADMIN_SCRIPT_STORAGE')
        if (!root) throw new IllegalStateException('Script storage not configured')
        Path path = Paths.get(root).toAbsolutePath().normalize().resolve(ws.storageFile).normalize()
        if (!path.startsWith(Paths.get(root).toAbsolutePath().normalize()) || !Files.isRegularFile(path)) throw new IllegalArgumentException('Script unavailable')
        path
    }

    void progress(RemoteWorker worker, Long id, String status, int percent, String message) {
        ServerJob job = owned(worker,id)
        if (!(status in ['RUNNING','UPLOADING_RESULTS','FAILED'])) throw new IllegalArgumentException('Invalid state')
        if (percent < 0 || percent > 100) throw new IllegalArgumentException('Invalid progress')
        job.status = status
        job.progressPercent = percent
        job.resultMessage = (message ?: '').take(2000)
        if (status == 'FAILED') job.completedAt = new Date()
        else job.leaseUntil = new Date(System.currentTimeMillis() + 30L*60L*1000L)
        job.save(failOnError:true, flush:true)
    }

    void complete(RemoteWorker worker, Long id, Path uploadedFile) {
        ServerJob job = owned(worker,id)
        if (uploadedFile == null || !Files.isRegularFile(uploadedFile) || Files.size(uploadedFile) == 0 || Files.size(uploadedFile) > maxResultSize()) throw new IllegalArgumentException('Invalid result size')
        String root = System.getenv('SERVER_ADMIN_JOB_STORAGE')
        if (!root) throw new IllegalStateException('Job storage not configured')
        Path dir = Paths.get(root).toAbsolutePath().normalize()
        Files.createDirectories(dir)
        // Validate ZIP central directory before accepting results.
        Path tmp = uploadedFile
        try {
            java.util.zip.ZipFile zip = new java.util.zip.ZipFile(tmp.toFile())
            try {
                if (zip.size() == 0 || zip.size() > 10000) throw new IllegalArgumentException('Invalid ZIP entries')
                def entries = zip.entries()
                while (entries.hasMoreElements()) {
                    String name = entries.nextElement().name
                    if (!name || name.startsWith('/') || name.startsWith('\\') || name.contains('\\') || name.split('/').contains('..')) throw new IllegalArgumentException('Unsafe ZIP entry')
                }
            } finally { zip.close() }
            String name = 'result-' + job.id + '.zip'
            Files.move(tmp, dir.resolve(name), StandardCopyOption.REPLACE_EXISTING)
            job.resultFileName = name
            job.status = 'COMPLETED'
            job.progressPercent = 100
            job.completedAt = new Date()
            job.resultMessage = 'Result ZIP received'
            job.save(failOnError:true,flush:true)
            String route = JobResultRoute.validate(job.routeData ?: JobResultRoute.legacyDefault(job.jobType))
            def jobParams = new JsonSlurper().parseText(job.parametersJson ?: '{}')
            boolean eventJob = jobParams instanceof Map && jobParams.eventId != null
            Path routedZip = eventJob && route != 'JOB_RESULTS' ? serverEventReturnFilterService.filteredCopy(dir.resolve(name)) : dir.resolve(name)
            try {
            if (route == '3D_VIEWER') {
                try {
                    String message = grailsApplication.mainContext.getBean('plmCadConversionService')
                        .importWorkerResult(job, routedZip)
                    job.resultMessage = message
                    job.save(failOnError:true, flush:true)
                } catch (Exception ex) {
                    log.error(job.jobType + ' result import failed for job ' + job.id, ex)
                    job.status = 'FAILED'
                    job.resultMessage = (job.jobType + ' import failed: ' + ex.message).take(2000)
                    job.save(failOnError:true,flush:true)
                }
            }
            else if (route == 'METADATA') {
                try {
                    // CAD_TO_META output is structured PLM data, not an attachment.
                    // The PLM importer validates the CAD revision and SHA-1.
                    grailsApplication.mainContext.getBean('plmCadMetadataImportService')
                        .importResult(job, routedZip)
                    // Attach only assembly.json from metadata jobs; never logs or metadata intermediates.
                    grailsApplication.mainContext.getBean('plmGeneratedAttachmentImportService')
                        .importJobResult(job, routedZip)
                    job.resultMessage = 'CAD metadata imported into PLM'
                    job.save(failOnError:true, flush:true)
                } catch (Exception ex) {
                    log.error('CAD metadata import failed for job ' + job.id, ex)
                    job.status = 'FAILED'
                    job.resultMessage = ('Metadata import failed: ' + ex.message).take(2000)
                    job.save(failOnError:true, flush:true)
                }
            }
            else if (route == 'DRAWINGS') {
                try {
                    String message = grailsApplication.mainContext.getBean('plmGeneratedDrawingImportService')
                        .importJobResult(job, routedZip)
                    job.resultMessage = message
                    job.save(failOnError:true, flush:true)
                } catch (Exception ex) {
                    log.error('Generated drawing import failed for job ' + job.id, ex)
                    job.status = 'FAILED'
                    job.resultMessage = ('Drawing import failed: ' + ex.message).take(2000)
                    job.save(failOnError:true, flush:true)
                }
            }
            else if (route == 'ATTACHMENTS') {
                try {
                    grailsApplication.mainContext.getBean('plmGeneratedAttachmentImportService')
                        .importJobResult(job, routedZip)
                } catch (Exception ex) {
                    log.error('Generated attachment import failed for job ' + job.id, ex)
                    job.status = 'FAILED'
                    job.resultMessage = ('Attachment import failed: ' + ex.message).take(2000)
                    job.save(failOnError:true, flush:true)
                }
            }
            else if (route != 'JOB_RESULTS') {
                // No importer is installed for this destination yet. Preserve the ZIP,
                // but do not report a successful PLM import or misroute the payload.
                job.resultMessage = ('Result ZIP stored; ' + route + ' importer not configured').take(2000)
                job.save(failOnError:true, flush:true)
            }
            } finally { if (routedZip != dir.resolve(name)) Files.deleteIfExists(routedZip) }
        } finally { Files.deleteIfExists(tmp) }
    }
}
