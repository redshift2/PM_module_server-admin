package serveradmin

import grails.gorm.transactions.Transactional
import org.springframework.web.multipart.MultipartFile
import java.nio.file.*
import java.security.MessageDigest
import java.util.UUID
import groovy.json.JsonOutput

@Transactional
class WorkerScriptService {
    WorkerScript upload(MultipartFile file, String name, String version, String jobType, String username) {
        if (!file || file.empty || file.size > 1024L * 1024L) throw new IllegalArgumentException('Python script required (max 1 MB)')
        if (!(name ==~ /[A-Za-z0-9_.-]{1,120}/) || !(version ==~ /[A-Za-z0-9_.-]{1,50}/)) throw new IllegalArgumentException('Invalid script name/version')
        if (!(jobType ==~ /[A-Z0-9_]{2,80}/)) throw new IllegalArgumentException('Invalid job type')
        String root = System.getenv('SERVER_ADMIN_SCRIPT_STORAGE')
        if (!root) throw new IllegalStateException('SERVER_ADMIN_SCRIPT_STORAGE must be configured')
        byte[] bytes = file.bytes
        Map embeddedSchema = EmbeddedWorkerScriptSchema.extract(bytes)
        String hash = MessageDigest.getInstance('SHA-256').digest(bytes).encodeHex().toString()
        Path dir = Paths.get(root).toAbsolutePath().normalize()
        Files.createDirectories(dir)
        String stored = UUID.randomUUID().toString() + '.py'
        Path target = dir.resolve(stored)
        Files.write(target, bytes, StandardOpenOption.CREATE_NEW)
        try {
            return new WorkerScript(name:name, scriptVersion:version, jobType:jobType,
                sha256:hash, storageFile:stored, uploadedBy:username, enabled:true,
                configurationSchemaJson:JsonOutput.toJson(embeddedSchema ?: [fields:[]])).save(failOnError:true,flush:true)
        } catch(Exception e) { Files.deleteIfExists(target); throw e }
    }
    void setEnabled(Long id, boolean enabled) {
        WorkerScript script = WorkerScript.get(id)
        if (!script) throw new IllegalArgumentException('Script not found')
        script.enabled = enabled
        script.save(failOnError:true,flush:true)
    }
    void deleteScript(Long id) {
        WorkerScript script = WorkerScript.get(id)
        if (!script) throw new IllegalArgumentException('Script not found')
        // Disable rules rather than silently switching them to another script.
        ServerEventRule.findAllByScriptId(id).each { rule ->
            rule.enabled = false
            rule.scriptId = null
            rule.save(failOnError:true)
        }
        // Event action script IDs are historical snapshots, not foreign keys.
        List<ServerJob> referenced = ServerJob.findAllByAssignedScriptId(id)
        referenced.addAll(ServerJob.list().findAll { job ->
            try { new groovy.json.JsonSlurper().parseText(job.parametersJson ?: '{}').scriptId?.toString() == id.toString() }
            catch (Exception ignored) { false }
        })
        referenced = referenced.unique { it.id }
        referenced.each { ServerJob job ->
            if (job.status in ['QUEUED', 'ASSIGNED', 'RUNNING', 'UPLOADING_RESULTS']) {
                job.status = 'CANCELLED'
                job.resultMessage = 'Cancelled because its worker script was deleted.'
                job.completedAt = new Date()
                job.leaseUntil = null
            }
            job.assignedScriptId = null
            job.save(failOnError:true)
        }
        ServerJob.withSession { it.flush() }
        // Delete DB record first; a missing file is harmless, but a failed DB delete
        // must not remove the script needed by the dispatcher.
        String storageFile = script.storageFile
        script.delete(flush:true)
        String root = System.getenv('SERVER_ADMIN_SCRIPT_STORAGE')
        if (root && storageFile ==~ /[0-9a-fA-F-]{36}\.py/) {
            // File cleanup is best-effort. The database record is authoritative.
            try { Files.deleteIfExists(Paths.get(root).toAbsolutePath().normalize().resolve(storageFile)) }
            catch (Exception ignored) { log.warn('Unable to remove script file ' + storageFile) }
        }
    }
}
