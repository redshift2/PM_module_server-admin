<div class="pm-shell" data-pm-theme="dark">
<g:render template="/shared/pmShellStyles"/>
<g:render template="/shared/pmShellSidebar"/>
<div class="pm-main">
<g:render template="/shared/pmShellHeader" model="[moduleTitle:'Server Administration']"/>
<main class="pm-content">
<g:render template="theme"/>
<main class="sa-main">
<nav class="sa-tabs" aria-label="Server administration tabs">
<a href="${request.contextPath}/serverAdmin/serverInfo" class="${tab=='info'?'active':''}">Server Info</a>
<a href="${request.contextPath}/serverAdmin/jobQueue" class="${tab=='jobs'?'active':''}">Job Queue</a>
<g:if test="${isAdmin}">
<a href="/serverAdmin/authorization" class="${tab=='auth'?'active':''}">Authorization</a>
<a href="${request.contextPath}/serverAdmin/serverStatus" class="${tab=='status'?'active':''}">Server Status</a>
<a href="${request.contextPath}/serverAdmin/maintenance" class="${tab=='maintenance'?'active':''}">Server Maintenance</a>
<a href="${request.contextPath}/serverAdmin/events" class="${tab=='events'?'active':''}">Event Manager</a>
<a href="${request.contextPath}/serverAdmin/emailServer" class="${tab=='email'?'active':''}">Email Server</a>
<a href="${g.createLink(controller:'serverAdmin',action:'workers')}" class="${tab=='workers'?'active':''}">Workers</a>
<a href="${g.createLink(controller:'serverAdmin',action:'templates')}" class="${tab=='templates'?'active':''}">Templates</a>
</g:if>
<!-- PM_ATTACHMENT_PAGES_V2 -->
<g:if test="${isAdmin}">
<a href="${request.contextPath}/serverAdmin/attachmentFiles" class="${tab=='attachmentFiles'?'active':''}">Files</a>
<a href="${request.contextPath}/serverAdmin/attachmentTagged" class="${tab=='attachmentTagged'?'active':''}">Tagged</a>
<a href="${request.contextPath}/serverAdmin/attachmentTerms" class="${tab=='attachmentTerms'?'active':''}">Terms</a>
</g:if>
</nav>
<g:if test="${flash.message}"><div class="sa-alert">${flash.message.encodeAsHTML()}</div></g:if>
<g:if test="${flash.error}"><div class="sa-alert sa-error">${flash.error.encodeAsHTML()}</div></g:if>
<g:if test="${tab=='info'}"><section class="sa-card"><h2>Installed Grails Modules</h2><div class="sa-body">
<table class="sa-table"><thead><tr><th>Module</th><th>Version</th><th>Type</th></tr></thead><tbody>
<g:each in="${modules}" var="module"><tr><td>${module.name?.encodeAsHTML()}</td><td>${module.version?.encodeAsHTML()}</td><td>${module.type?.encodeAsHTML()}</td></tr></g:each>
<g:if test="${!modules}"><tr><td colspan="3">Module information is unavailable.</td></tr></g:if>
</tbody></table><p class="sa-muted">Application modules are detected from deployed classes; their versions are shown when build metadata is available.</p></div></section></g:if>
<g:elseif test="${tab=='status'}">
<section class="sa-card"><h2>Server Status <button type="button" class="sa-btn" onclick="pmStatusRefresh()">Refresh</button></h2>
<div class="sa-body">
<style>
.pm-status-grid{display:grid;grid-template-columns:repeat(auto-fit,minmax(230px,1fr));gap:12px;margin:14px 0}
.pm-status-card{padding:16px;border:1px solid #526276;border-radius:8px;background:rgba(120,145,170,.08)}
.pm-status-card h3{margin:0 0 10px}.pm-status-card p{margin:6px 0}
.pm-status-card progress{width:100%;height:14px}
#pm-server-log{width:100%;height:390px;overflow:auto;white-space:pre-wrap;overflow-wrap:anywhere;background:#101923;color:#dce8f5;padding:14px;border-radius:7px;font:12px/1.5 monospace;box-sizing:border-box}
</style>
<p class="sa-muted">Live statistics update every 5 seconds. User/session counts require Spring Security session tracking; unavailable metrics are shown as N/A.</p>
<div class="pm-status-grid">
<div class="pm-status-card"><h3>CPU</h3><p>System: <strong id="pm-cpu-system">—</strong></p><progress id="pm-cpu-bar" max="100" value="0"></progress><p>JVM process: <strong id="pm-cpu-jvm">—</strong></p><p>Processors: <span id="pm-cpu-cores">—</span></p><p>Load average: <span id="pm-cpu-load">—</span></p></div>
<div class="pm-status-card"><h3>Memory</h3><p>JVM heap: <strong id="pm-heap">—</strong></p><progress id="pm-heap-bar" max="100" value="0"></progress><p>System RAM: <span id="pm-ram">—</span></p></div>
<div class="pm-status-card"><h3>Users</h3><p>Logged-in users: <strong id="pm-users-online">—</strong></p><p>Active sessions: <span id="pm-users-sessions">—</span></p><p>Registered users: <span id="pm-users-total">—</span></p></div>
<div class="pm-status-card"><h3>Server</h3><p>Uptime: <strong id="pm-uptime">—</strong></p><p>Java: <span id="pm-java">—</span></p><p>OS: <span id="pm-os">—</span></p></div>
<div class="pm-status-card"><h3>Database Storage</h3><p class="sa-muted">/database</p><p>Disk used: <strong id="pm-db-disk">—</strong></p><progress id="pm-db-bar" max="100" value="0"></progress><p>Available: <span id="pm-db-free">—</span></p><p>Database files: <strong id="pm-db-data">—</strong></p></div>
<div class="pm-status-card"><h3>Vault Storage</h3><p class="sa-muted">/root/intranetFilesDev</p><p>Disk used: <strong id="pm-vault-disk">—</strong></p><progress id="pm-vault-bar" max="100" value="0"></progress><p>Available: <span id="pm-vault-free">—</span></p><p>Vault files: <strong id="pm-vault-data">—</strong></p></div>
</div>
<h3>Server Logs</h3><p class="sa-muted" id="pm-log-message"></p>
<p><a class="sa-btn" href="${request.contextPath}/serverAdmin/downloadServerLogs">Download Logs</a></p>
<pre id="pm-server-log" aria-label="Recent server logs">Loading…</pre>
</div></section>
<script>
(function(){
const root='${request.contextPath}';
const el=id=>document.getElementById(id);
const put=(id,v)=>{el(id).textContent=v===null||v===undefined?'N/A':String(v)};
const bytes=v=>v===null||v===undefined||v<0?'N/A':(v/1048576).toFixed(1)+' MiB';
const pct=v=>v===null||v===undefined?'N/A':v+'%';
const bar=(id,value,total)=>{el(id).value=total>0?Math.min(100,100*value/total):0};
window.pmStatusRefresh=async function(){
try{
const response=await fetch(root+'/serverAdmin/serverStatusData',{credentials:'same-origin',cache:'no-store'});
if(!response.ok)throw new Error('HTTP '+response.status);
const d=await response.json();
put('pm-cpu-system',pct(d.cpu.systemPercent));put('pm-cpu-jvm',pct(d.cpu.processPercent));put('pm-cpu-cores',d.cpu.cores);put('pm-cpu-load',d.cpu.loadAverage);
el('pm-cpu-bar').value=d.cpu.systemPercent||0;
put('pm-heap',bytes(d.memory.heapUsed)+' / '+bytes(d.memory.heapMax));bar('pm-heap-bar',d.memory.heapUsed,d.memory.heapMax);
put('pm-ram',bytes(d.memory.physicalTotal-d.memory.physicalFree)+' / '+bytes(d.memory.physicalTotal));
put('pm-users-online',d.users.loggedInUsers);put('pm-users-sessions',d.users.activeSessions);put('pm-users-total',d.users.registeredUsers);
const mins=Math.floor(d.server.uptimeMillis/60000);put('pm-uptime',Math.floor(mins/1440)+'d '+Math.floor(mins%1440/60)+'h '+mins%60+'m');
put('pm-java',d.server.javaVersion);put('pm-os',d.server.os);
for(const [key,info] of [['db',d.storage.database],['vault',d.storage.vault]]){
 if(!info||!info.available){put('pm-'+key+'-disk',info?.message||'N/A');put('pm-'+key+'-free','N/A');put('pm-'+key+'-data','N/A');bar('pm-'+key+'-bar',0,0);continue;}
 put('pm-'+key+'-disk',bytes(info.total-info.free)+' / '+bytes(info.total));bar('pm-'+key+'-bar',info.total-info.free,info.total);
 put('pm-'+key+'-free',bytes(info.usable));put('pm-'+key+'-data',bytes(info.dataBytes)+(info.complete?'':' (partial scan)'));
 }
put('pm-log-message',d.logs.message||'Recent log output (last 150 KiB).');
const log=el('pm-server-log');if(log.textContent!==d.logs.text){const bottom=log.scrollTop+log.clientHeight>=log.scrollHeight-30;log.textContent=d.logs.text||'(No log entries)';if(bottom)log.scrollTop=log.scrollHeight;}
}catch(e){put('pm-log-message','Status refresh failed: '+e.message)}
};
window.pmStatusRefresh();setInterval(window.pmStatusRefresh,5000);
})();
</script>
</g:elseif>
<g:elseif test="${tab=='jobs'}"><section class="sa-card"><h2>Job Queue</h2><div class="sa-body">
<p class="sa-muted">Jobs are assigned to approved workers with matching capabilities and an enabled script.</p>
<g:if test="${isAdmin}">
<form method="post" action="${request.contextPath}/serverAdmin/deleteCompletedJobs"
      onsubmit="return confirm('Delete ALL completed jobs? This cannot be undone. Failed, queued, and running jobs will remain.');"
      style="margin:10px 0">
  <button type="submit" class="sa-btn">Delete All Completed Jobs</button>
</form>
</g:if>
<g:if test="${isAdmin}"><form method="post" action="${request.contextPath}/serverAdmin/submitJob">
<select name="jobType" required><option value="MAINTENANCE_REVIEW">Maintenance Review</option><option value="EVENT_REPORT">Event Report</option></select>
<select name="routeData" required><g:each in="${routeOptions}" var="opt"><option value="${opt.key}">${opt.value}</option></g:each></select>
<button class="sa-btn sa-primary" type="submit">Submit Job</button></form></g:if>
<g:if test="${isAdmin}"><h3>Submit remote-worker package</h3>
<form method="post" enctype="multipart/form-data" action="${request.contextPath}/serverAdmin/submitPackageJob">
<input type="file" name="file" accept=".zip,application/zip" required />
<select name="routeData" required><g:each in="${routeOptions}" var="opt"><option value="${opt.key}">${opt.value}</option></g:each></select>
<button class="sa-btn sa-primary" type="submit">Queue ZIP Package</button></form>
<p class="sa-muted">ZIP is dispatched when an enabled REMOTE_PACKAGE script is available.</p></g:if>
<table class="sa-table"><thead><tr><th>ID</th><th>Type</th><th>Route Data</th><th>Status</th><th>Submitted by</th><th>Package</th><th>Worker</th><th>Progress</th><th>Part</th><th>Result</th><th>Created</th><g:if test="${isAdmin}"><th>Actions</th></g:if></tr></thead><tbody>
<g:each in="${jobs}" var="job"><tr><td>${job.id}</td><td>${job.jobType?.encodeAsHTML()}</td><td>${(routeOptions[job.routeData ?: serveradmin.JobResultRoute.legacyDefault(job.jobType)] ?: "Unknown").encodeAsHTML()}</td><td>${job.status?.encodeAsHTML()}</td><td>${job.submittedBy?.encodeAsHTML()}</td><td>${job.packageFileName?.encodeAsHTML() ?: "—"}</td><td>${job.assignedWorkerId ? ((workerNames[job.assignedWorkerId] ?: "Unknown worker").encodeAsHTML()) : "—"}</td><td>${job.progressPercent ?: 0}%</td><td><g:if test="${jobPartIds[job.id]}"><a class="sa-btn" href="${request.contextPath}/plm/showPart/${jobPartIds[job.id]}" title="Open PLM part #${jobPartIds[job.id]}">Open Part</a></g:if><g:else>—</g:else></td><td><g:if test="${job.resultFileName}"><a href="${request.contextPath}/serverAdmin/downloadJobResult?id=${job.id}">Download ZIP</a></g:if><g:else>—</g:else></td><td>${job.dateCreated}</td><g:if test="${isAdmin}"><td>
<g:if test="${job.status in ['QUEUED','ASSIGNED','RUNNING','UPLOADING_RESULTS']}">
<form method="post" action="${request.contextPath}/serverAdmin/cancelJob" onsubmit="return confirm('Cancel job #${job.id}? The worker process will not be terminated.');" style="margin:0">
<input type="hidden" name="id" value="${job.id}" />
<button type="submit" class="sa-btn">Kill Job</button></form>
</g:if>
<g:else>
<form method="post" action="${request.contextPath}/serverAdmin/deleteQueuedJob" onsubmit="return confirm('Delete job #${job.id}? This cannot be undone.');" style="margin:0">
<input type="hidden" name="id" value="${job.id}" />
<button type="submit" class="sa-btn">Delete</button></form>
</g:else>
</td></g:if></tr></g:each>
</tbody></table></div></section></g:elseif>
<g:elseif test="${tab=='events'}"><section class="sa-card"><h2>Event Manager</h2><div class="sa-body">
<p class="sa-muted">Audit events reported by PLM, Materials, and future DCN modules. Modules must call ServerEventService.record(...) after successful changes.</p>
<h3>Returned worker file filter</h3>
<p class="sa-muted">Extensions excluded from Event Manager result routing. The original worker result ZIP is preserved.</p>
<form method="post" action="${request.contextPath}/serverAdmin/saveEventReturnFilter" id="eventReturnFilterForm" onsubmit="return eventFilterSubmit()">
<input type="hidden" name="extensions" id="eventFilterExtensions" value="${returnFileFilter?.encodeAsHTML()}" />
<div style="display:flex;align-items:flex-start;gap:10px;flex-wrap:wrap">
<select id="eventFilterList" size="6" multiple="multiple" aria-label="Excluded file extensions" style="min-width:240px;min-height:130px"></select>
<div style="display:flex;flex-direction:column;gap:8px">
<div style="display:flex;gap:6px"><input id="eventFilterNew" type="text" placeholder="Extension (e.g. tmp)" maxlength="30" style="width:165px" onkeydown="if(event.key==='Enter'){event.preventDefault();eventFilterAdd();}" /><button type="button" class="sa-btn" onclick="eventFilterAdd()">Add</button></div>
<button type="button" class="sa-btn" onclick="eventFilterDelete()">Delete selected</button>
<button type="submit" class="sa-btn sa-primary">Save Filter</button>
</div></div>
</form>
<script>
(function(){
  var hidden=document.getElementById('eventFilterExtensions');
  var list=document.getElementById('eventFilterList');
  var input=document.getElementById('eventFilterNew');
  function values(){return Array.prototype.map.call(list.options,function(o){return o.value;});}
  function add(value){
    value=(value||'').trim().toLowerCase().replace(/^\.+/,'');
    if(!/^[a-z0-9][a-z0-9_+-]*$/.test(value)){alert('Enter a valid file extension without a dot.');return false;}
    if(values().indexOf(value)>=0){return false;}
    list.add(new Option('.'+value,value));return true;
  }
  (hidden.value||'log,pyc').split(',').forEach(function(value){if(value.trim())add(value);});
  window.eventFilterAdd=function(){if(add(input.value)){input.value='';input.focus();}};
  window.eventFilterDelete=function(){for(var i=list.options.length-1;i>=0;i--){if(list.options[i].selected)list.remove(i);}};
  window.eventFilterSubmit=function(){hidden.value=values().join(',');return true;};
})();
</script>
<h3>Create event action rule</h3>
<form method="post" action="${request.contextPath}/serverAdmin/createEventRule">
<input name="name" placeholder="Rule name" maxlength="120" required />
<select name="eventType"><g:each in="${serveradmin.ServerEventService.KNOWN_TYPES.toList().sort()}" var="eventType"><option value="${eventType}">${eventType}</option></g:each></select>
<select name="actionType"><option value="LOG">Log</option><option value="EMAIL">Email</option><option value="SUBMIT_JOB">Submit Job</option></select>
<input name="destination" placeholder="Email address (for EMAIL)" maxlength="255" />
<select name="jobDestination"><option value="">Job type (for SUBMIT_JOB)</option><g:each in="${activeJobTypes}" var="jt"><option value="${jt.encodeAsHTML()}">${jt.encodeAsHTML()}</option></g:each></select>
<select name="routeData" required><g:each in="${routeOptions}" var="opt"><option value="${opt.key}">${opt.value}</option></g:each></select>
<button class="sa-btn sa-primary" type="submit">Add Rule</button></form>
<p class="sa-muted">Job types come from enabled worker scripts. Select Submit Job and choose a job type; for Email, enter an email address.</p>
<h3>Rules</h3><table class="sa-table"><thead><tr><th>Name / Event</th><th>Action / Destination</th><th>Enabled</th><th>Manage</th></tr></thead><tbody>
<g:each in="${rules}" var="rule"><tr><td colspan="4">
<form method="post" action="${request.contextPath}/serverAdmin/updateEventRule" style="display:flex;flex-wrap:wrap;gap:6px;align-items:center">
<input type="hidden" name="id" value="${rule.id}" />
<input name="name" value="${rule.name?.encodeAsHTML()}" maxlength="120" required />
<select name="eventType"><g:each in="${serveradmin.ServerEventService.KNOWN_TYPES.toList().sort()}" var="eventType"><option value="${eventType}" ${rule.eventType == eventType ? 'selected="selected"' : ''}>${eventType}</option></g:each></select>
<select name="actionType"><g:each in="${['LOG','EMAIL','SUBMIT_JOB']}" var="at"><option value="${at}" ${rule.actionType == at ? 'selected="selected"' : ''}>${at}</option></g:each></select>
<input name="destination" value="${rule.actionType == 'SUBMIT_JOB' ? '' : rule.destination?.encodeAsHTML()}" placeholder="Email address" maxlength="255" />
<select name="jobDestination"><option value="">Job type</option><g:each in="${(activeJobTypes + (rule.actionType == 'SUBMIT_JOB' ? [rule.destination] : [])).findAll { it }.unique().sort()}" var="jt"><option value="${jt.encodeAsHTML()}" ${rule.destination == jt ? 'selected="selected"' : ''}>${jt.encodeAsHTML()}</option></g:each></select>
<select name="routeData" required><g:each in="${routeOptions}" var="opt"><option value="${opt.key}" ${((rule.routeData ?: serveradmin.JobResultRoute.legacyDefault(rule.destination)) == opt.key) ? 'selected="selected"' : ''}>${opt.value}</option></g:each></select>
<select name="enabled"><option value="true" ${rule.enabled ? 'selected="selected"' : ''}>Enabled</option><option value="false" ${!rule.enabled ? 'selected="selected"' : ''}>Disabled</option></select>
<button class="sa-btn" type="submit">Save</button></form>
<form method="post" action="${request.contextPath}/serverAdmin/deleteEventRule" onsubmit="return confirm('Delete this event rule? Rules with event history must be disabled instead.');" style="display:inline"><input type="hidden" name="id" value="${rule.id}"/><button class="sa-btn" type="submit">Delete</button></form>
</td></tr></g:each>
</tbody></table><h3>Recent events</h3>
<table class="sa-table"><thead><tr><th>Time</th><th>Module</th><th>Event</th><th>Entity</th><th>Actor</th><th>Message</th></tr></thead><tbody>
<g:each in="${events}" var="evt"><tr><td>${evt.dateCreated}</td><td>${evt.sourceModule?.encodeAsHTML()}</td><td>${evt.eventType?.encodeAsHTML()}</td><td>${evt.entityType?.encodeAsHTML()} ${evt.entityId?.encodeAsHTML()}</td><td>${evt.actor?.encodeAsHTML()}</td><td>${evt.message?.encodeAsHTML()}</td></tr></g:each>
</tbody></table><h3>Pending actions</h3><table class="sa-table"><thead><tr><th>Event</th><th>Action</th><th>Status</th><th>Destination</th><th>Dispatch</th></tr></thead><tbody>
<g:each in="${actions}" var="action"><tr><td>${action.event?.eventType?.encodeAsHTML()}</td><td>${action.actionType?.encodeAsHTML()}</td><td>${action.status?.encodeAsHTML()}</td><td>${action.destination?.encodeAsHTML()}</td><td>
<g:if test="${action.actionType == 'EMAIL' && action.status == 'QUEUED'}"><form method="post" action="${request.contextPath}/serverAdmin/sendEventEmail"><input type="hidden" name="id" value="${action.id}"/><button class="sa-btn" type="submit">Send Email</button></form></g:if></td></tr></g:each>
</tbody></table></div></section></g:elseif>
<g:elseif test="${tab=='workers'}">
<style>
.sa-worker-dot{display:inline-block;width:11px;height:11px;border-radius:50%;vertical-align:middle;margin-right:7px;border:1px solid rgba(0,0,0,.25)}
.sa-worker-online{background:#25c65a;box-shadow:0 0 0 2px rgba(37,198,90,.16)}
.sa-worker-offline{background:#ed4545;box-shadow:0 0 0 2px rgba(237,69,69,.14)}
.sa-worker-status{white-space:nowrap}
</style>
<script>
(function(){
  // Only reload the worker tab, never interrupt other admin pages.
  window.setInterval(function(){
    if (document.visibilityState === 'visible' && !document.querySelector('input:focus, textarea:focus, select:focus')) {
      window.location.reload();
    }
  }, 20000);
})();
</script>
<section class="sa-card"><h2>Remote Workers</h2><div class="sa-body">
<p class="sa-muted">New workers require administrator approval. ALL_JOBS matches any job type, but does not bypass approval or software requirements. Heartbeats are signed with Ed25519.</p>
<table class="sa-table"><thead><tr><th>Name</th><th>Build Version</th><th>Worker ID</th><th>Connection</th><th>Approval status</th><th>Capabilities</th><th>Last seen</th><th>Worker status</th><th>Approval</th></tr></thead><tbody>
<g:each in="${workers}" var="w"><tr><td>${w.workerName?.encodeAsHTML()}</td><td>${w.buildVersion?.encodeAsHTML() ?: "Unknown"}</td><td>${w.workerId?.encodeAsHTML()}</td><td class="sa-worker-status"><g:set var="workerOnline" value="${w.status == 'APPROVED' && w.lastSeen != null && (System.currentTimeMillis() - w.lastSeen.time) >= 0L && (System.currentTimeMillis() - w.lastSeen.time) <= 60000L}"/><span class="sa-worker-dot ${workerOnline ? 'sa-worker-online' : 'sa-worker-offline'}" aria-hidden="true"></span>${workerOnline ? 'Connected' : 'Disconnected'}</td><td>${w.status?.encodeAsHTML()}</td><td>${w.capabilities?.encodeAsHTML()}</td><td>${w.lastSeen ?: 'Never'}</td><td class="sa-worker-status"><g:set var="activeWorkerJobs" value="${activeJobsByWorker?.get(w.workerId) ?: []}"/><g:if test="${w.status != 'APPROVED'}">${w.status?.encodeAsHTML()}</g:if><g:elseif test="${!workerOnline}">Offline</g:elseif><g:elseif test="${activeWorkerJobs}">Working — <g:each in="${activeWorkerJobs}" var="activeJob" status="i">${i > 0 ? ', ' : ''}${activeJob.jobType?.encodeAsHTML()}</g:each></g:elseif><g:else>Online — Idle</g:else></td><td>
<g:if test="${w.status == 'PENDING_APPROVAL'}"><form method="post" action="/serverAdmin/setWorkerStatus"><input type="hidden" name="id" value="${w.id}"/><button class="sa-btn sa-primary" name="status" value="APPROVED">Approve</button><button class="sa-btn" name="status" value="REJECTED">Reject</button></form></g:if>
<g:elseif test="${w.status == 'APPROVED'}"><form method="post" action="/serverAdmin/setWorkerStatus"><input type="hidden" name="id" value="${w.id}"/><button class="sa-btn" name="status" value="REVOKED">Revoke</button></form></g:elseif>
<form method="post" action="${request.contextPath}/serverAdmin/deleteWorker" onsubmit="return confirm('Permanently delete this worker?');"><input type="hidden" name="id" value="${w.id}"/><button class="sa-btn" type="submit">Delete Worker</button></form>
</td></tr></g:each></tbody></table></div></section>
<section class="sa-card"><h2>GitHub Script Catalog</h2><div class="sa-body">
<p class="sa-muted">Refresh the approved repository manifest to see scripts available for installation. New scripts are installed disabled until reviewed and enabled.</p>
<form method="post" action="${request.contextPath}/serverAdmin/refreshWorkerScriptCatalog"><button type="submit" class="sa-btn sa-primary">Refresh Scripts</button></form>
<table class="sa-table"><thead><tr><th>Script</th><th>Version</th><th>Job Type</th><th>Description</th><th>Installed</th><th>Action</th></tr></thead><tbody>
<g:each in="${catalogScripts}" var="entry" status="idx"><tr>
<td>${entry.name?.encodeAsHTML()}</td><td>${entry.version?.encodeAsHTML()}</td><td>${entry.jobType?.encodeAsHTML()}</td><td>${entry.description?.encodeAsHTML()}</td>
<td>${scripts.any { it.name == entry.name && it.scriptVersion == entry.version && it.jobType == entry.jobType } ? 'Yes' : 'No'}</td>
<td><g:if test="${!scripts.any { it.name == entry.name && it.scriptVersion == entry.version && it.jobType == entry.jobType }}"><form method="post" action="${request.contextPath}/serverAdmin/installWorkerCatalogScript"><input type="hidden" name="index" value="${idx}"/><button type="submit" class="sa-btn">Install (Disabled)</button></form></g:if></td>
</tr></g:each>
</tbody></table></div></section>
<section class="sa-card"><h2>Job-specific Python Scripts</h2><div class="sa-body"><p class="sa-muted">Upload an approved script version for a job type. Uploads are disabled by default. Enabled scripts are delivered with matching jobs.</p>
<form method="post" action="/serverAdmin/uploadWorkerScript" enctype="multipart/form-data">
<input name="name" placeholder="Script name" required maxlength="120"/><input name="version" placeholder="Version (e.g. 1.0)" required maxlength="50"/><select name="jobType" required aria-label="Job type">
<option value="" selected="selected" disabled="disabled">Select job type</option>
<g:each in="${validScriptJobTypes}" var="jt"><option value="${jt.encodeAsHTML()}">${jt.encodeAsHTML()}</option></g:each>
</select><input type="file" name="file" accept=".py" required/><button class="sa-btn sa-primary">Upload Script</button></form>
<g:each in="${scripts.groupBy { it.jobType ?: 'Other' }.sort { a,b -> a.key <=> b.key }}" var="group">
<details class="sa-script-group" style="margin:12px 0;border:1px solid var(--pm-border,#556);border-radius:6px;padding:12px">
<summary style="cursor:pointer;font-weight:600">${group.key?.encodeAsHTML()} <span class="sa-muted">(${group.value.size()} scripts) ▾</span></summary>
<table class="sa-table"><thead><tr><th>Name</th><th>Version</th><th>SHA-256</th><th>Enabled</th><th>Action</th></tr></thead><tbody>
<g:each in="${group.value}" var="script"><tr><td>${script.name?.encodeAsHTML()}</td><td>${script.scriptVersion?.encodeAsHTML()}</td><td>${script.sha256?.encodeAsHTML()}</td><td>${script.enabled}</td><td><form method="post" action="${request.contextPath}/serverAdmin/setWorkerScriptEnabled"><input type="hidden" name="id" value="${script.id}"/><input type="hidden" name="enabled" value="${script.enabled ? 'false':'true'}"/><button class="sa-btn">${script.enabled ? 'Disable':'Enable'}</button></form><form method="post" action="${request.contextPath}/serverAdmin/deleteWorkerScript" onsubmit="return confirm(this.forceDelete.checked ? 'FORCE DELETE this script and detach its historical job references? Active jobs cannot be overridden.' : 'Permanently delete this script?');"><input type="hidden" name="id" value="${script.id}"/><label class="sa-muted"><input type="checkbox" name="forceDelete" value="true"/> Force delete (override history restriction)</label><button class="sa-btn" type="submit">Delete Script</button></form></td></tr></g:each></tbody></table>
</details></g:each>
</div></section></g:elseif>
<g:elseif test="${tab=='templates'}">
<section class="sa-card"><h2>Templates</h2><div class="sa-body">
<p class="sa-muted">Upload reusable FreeCAD and drawing templates. Templates are not version controlled. Uploading a file with the same name and category replaces it.</p>
<form method="post" action="${request.contextPath}/serverAdmin/uploadTemplate" enctype="multipart/form-data">
<select name="category" required><option value="FREECAD">FreeCAD Template</option><option value="DRAWING">Drawing Template</option></select>
<input type="file" name="file" required accept=".FCStd,.fcstd,.svg,.dxf,.pdf"/>
<input name="description" maxlength="500" placeholder="Description (optional)"/>
<button type="submit" class="sa-btn sa-primary">Upload Template</button>
</form>
<table class="sa-table"><thead><tr><th>Filename</th><th>Type</th><th>Description</th><th>Size</th><th>Uploaded</th><th>Actions</th></tr></thead><tbody>
<g:each in="${templates}" var="item"><tr><td>${item.name?.encodeAsHTML()}</td><td>${item.category?.encodeAsHTML()}</td><td>${item.description?.encodeAsHTML()}</td><td>${item.size} bytes</td><td>${item.uploadedAt?.encodeAsHTML()}</td><td>
<a class="sa-btn" href="${request.contextPath}/serverAdmin/downloadTemplate?id=${item.id?.encodeAsURL()}">Download</a>
<form method="post" action="${request.contextPath}/serverAdmin/deleteTemplate" onsubmit="return confirm('Delete this template?');" style="display:inline"><input type="hidden" name="id" value="${item.id}"/><button type="submit" class="sa-btn">Delete</button></form>
</td></tr></g:each>
</tbody></table></div></section>
</g:elseif>
<g:elseif test="${tab=='email'}"><section class="sa-card"><h2>Email Server Connection</h2><div class="sa-body">
<p>SMTP configuration is read from server environment variables. Passwords are never displayed.</p>
<table class="sa-table"><tr><th>Connection</th><td>${smtpConfigured ? 'Configured (not connection-tested)' : 'Not configured'}</td></tr><tr><th>Host</th><td>${smtpHost?.encodeAsHTML()}</td></tr><tr><th>Port</th><td>${smtpPort?.encodeAsHTML()}</td></tr><tr><th>From</th><td>${smtpFrom?.encodeAsHTML()}</td></tr></table>
<p class="sa-muted">Set SERVER_ADMIN_SMTP_HOST, SERVER_ADMIN_SMTP_PORT, SERVER_ADMIN_SMTP_FROM, SERVER_ADMIN_SMTP_USERNAME, SERVER_ADMIN_SMTP_PASSWORD and restart. SMTP transport supports STARTTLS and authentication.</p>
<h3>Send test email</h3><form method="post" action="${request.contextPath}/serverAdmin/testEmail"><input type="email" name="to" placeholder="Recipient address" required /><button type="submit" class="sa-btn sa-primary">Send Test Email</button></form>
</div></section></g:elseif>
<g:elseif test="${tab=='auth'}">
<section class="sa-card"><h2>OpenID Connect Providers</h2><div class="sa-body">
<p class="sa-muted">Configure Pocket ID or other OIDC providers. Enabled providers appear on the login page. Users can connect an external identity from Account Connections after signing in locally. Local login remains available.</p>
<table class="sa-table"><thead><tr><th>Name</th><th>Issuer</th><th>Enabled</th><th>Client ID</th><th>Action</th></tr></thead><tbody>
<g:each in="${oidcProviders}" var="p"><tr><td>${p.name?.encodeAsHTML()}</td><td>${p.issuer?.encodeAsHTML()}</td><td>${p.enabled ? 'Yes' : 'No'}</td><td>${p.clientId?.encodeAsHTML()}</td><td>
<form method="post" action="/serverAdmin/disableOidcProvider"><input type="hidden" name="id" value="${p.id}"/><button class="sa-btn" type="submit">Disable</button></form>
</td></tr></g:each>
</tbody></table>
<h3>Add or update provider</h3>
<form method="post" action="/serverAdmin/saveOidcProvider" style="display:grid;gap:10px;max-width:640px">
<label>Existing provider ID (leave blank for new)<input type="number" name="id" min="1" placeholder="New provider"/></label>
<label>Provider name<input type="text" name="name" placeholder="Pocket ID" maxlength="100" required/></label>
<label>Issuer URL<input type="url" name="issuer" placeholder="https://id.example.com" maxlength="500" required/></label>
<label>Client ID<input type="text" name="clientId" maxlength="255" required/></label>
<label>Client secret (leave empty to keep stored secret)<input type="password" name="clientSecret" autocomplete="new-password"/></label>
<label>Scopes<input type="text" name="scopes" value="openid profile email"/></label>
<label>Enabled <select name="enabled"><option value="false">No</option><option value="true">Yes (configuration only)</option></select></label>
<button type="submit" class="sa-btn sa-primary">Save Provider</button>
</form>
<p class="sa-muted">Set PM_OIDC_SECRET_KEY (32 random bytes, base64) on the server before saving a client secret. Do not reuse an encryption key from another environment.</p>
<h3>Linked identities</h3>
<table class="sa-table"><thead><tr><th>Local user</th><th>Provider</th><th>Issuer</th><th>Linked at</th></tr></thead><tbody>
<g:each in="${oidcLinks}" var="link"><tr><td>${link.user?.username?.encodeAsHTML()}</td><td>${link.provider?.name?.encodeAsHTML()}</td><td>${link.issuer?.encodeAsHTML()}</td><td>${link.linkedAt}</td></tr></g:each>
</tbody></table>
</div></section></g:elseif>
<g:elseif test="${tab=='maintenance'}">
<section class="sa-card"><h2>Generate Missing Lightweight 3D Previews</h2><div class="sa-body">
<p>Scan the latest revision of every PLM part and queue a GLB conversion only when its 3D preview is missing. Existing previews and already queued conversions are skipped.</p>
<form action="${request.contextPath}/serverAdmin/enqueueMissingGlb" method="post" onsubmit="return confirm(this.forceRecreate.checked ? 'Force regeneration of GLB previews for ALL latest parts? Existing previews remain available until replacement.' : 'Scan all latest PLM parts and queue missing GLB previews?');">
<label for="glbScriptId">Conversion script</label>
<select id="glbScriptId" name="scriptId" required>
<g:each in="${glbScripts}" var="script"><option value="${script.id}">${script.name?.encodeAsHTML()} (${script.scriptVersion?.encodeAsHTML()})</option></g:each>
</select>
<label class="sa-muted" style="display:block;margin:12px 0"><input type="checkbox" name="forceRecreate" value="true"/> Force recreation of lightweight 3D data for all parts (GLB)</label>
<button class="sa-btn sa-primary" type="submit" ${!glbScripts ? 'disabled' : ''}>Create Missing 3D Jobs</button>
</form><p class="sa-muted">Only enabled CAD_TO_GLB scripts are listed. Jobs route to 3D Viewer.</p>
</div></section>
<section class="sa-card"><h2>Refresh CAD Metadata</h2><div class="sa-body">
<p>Scan the latest CAD revision of every PLM part and queue a new CAD_TO_META worker job. This recalculates CAD properties, BOM and assembly metadata from the stored FreeCAD files. Existing active metadata jobs for the same part/version are skipped.</p>
<form action="${request.contextPath}/serverAdmin/enqueueCadMetadataRefresh" method="post" onsubmit="return confirm('Queue CAD metadata regeneration for all latest PLM parts? This can create many worker jobs.');">
<label for="metadataScriptId">Metadata script</label>
<select id="metadataScriptId" name="scriptId" required>
<g:each in="${metadataScripts}" var="script"><option value="${script.id}">${script.name?.encodeAsHTML()} (${script.scriptVersion?.encodeAsHTML()})</option></g:each>
</select>
<button class="sa-btn sa-primary" type="submit" ${!metadataScripts ? 'disabled' : ''}>Refresh CAD Metadata</button>
</form><p class="sa-muted">Requires an enabled CAD_TO_META script and a matching approved worker. Only latest CAD revisions are scanned; released CAD content is not modified.</p>
</div></section>
<section class="sa-card"><h2>Export and Metadata Snapshot</h2><div class="sa-body">
<p>Export PLM part metadata as CSV, or download a ZIP containing the metadata CSV and a backup scope notice.</p>
<a href="${request.contextPath}/serverAdmin/exportParts" class="sa-btn sa-primary">Export Parts Metadata (CSV)</a>
<a href="${request.contextPath}/serverAdmin/backup" class="sa-btn">Download Metadata Snapshot (ZIP)</a>
<p class="sa-muted">These are metadata exports, not complete database/CAD/attachment backups.</p></div></section>
<section class="sa-card"><h2>Materials Library Import / Export</h2><div class="sa-body">
<p>Export all material records and category hierarchy as JSON. Import a previously exported file to create or update matching materials and categories.</p>
<a class="sa-btn sa-primary" href="${request.contextPath}/serverAdmin/exportMaterials">Export Materials (JSON)</a>
<form action="${request.contextPath}/serverAdmin/importMaterials" method="post" enctype="multipart/form-data" style="margin-top:16px">
<input class="sa-file" type="file" name="file" accept=".json,application/json" required />
<button class="sa-btn sa-primary" type="submit">Import Materials (JSON)</button>
</form><p class="sa-muted">Imports merge by category name/parent and material name/category. Back up the library before importing. This does not import FreeCAD .FCMat files.</p>
</div></section>
<section class="sa-card"><h2>Bulk Import Part Metadata</h2><div class="sa-body">
<p>Upload a CSV with an <code>id</code> column to update existing parts in bulk. Supports label, descriptions, material, supplier, surface treatment, and DCN. Does not modify CAD content, lifecycle, version, or create new parts.</p>
<form action="${request.contextPath}/serverAdmin/importParts" method="post" enctype="multipart/form-data">
<input class="sa-file" type="file" name="file" accept=".csv,text/csv" required />
<button class="sa-btn sa-primary" type="submit">Import Metadata CSV</button>
</form>
<p class="sa-muted">New CAD part ingestion requires the FreeCAD protobuf upload protocol and is not implemented in this first version.</p></div></section>
</g:elseif>

<g:elseif test="${tab=='attachmentFiles'}">
<section class="sa-card"><h2>Files</h2><div class="sa-body">
<p class="sa-muted">Active attachment files. Existing attachment download and preview endpoints remain unchanged.</p>
<g:if test="${isAdmin}"><form method="post" enctype="multipart/form-data" action="${request.contextPath}/serverAdmin/attachmentUpload" style="margin-bottom:16px">
<input type="file" name="file" class="sa-file" required /> <button class="sa-btn sa-primary" type="submit">Upload File</button>
</form></g:if>
<table class="sa-table"><thead><tr><th>ID</th><th>File</th><th>Size</th><th>Version</th><th>Actions</th></tr></thead><tbody>
<g:each in="${attachmentFiles}" var="file"><tr><td>${file.id}</td><td>${file.originalName?.encodeAsHTML()}</td><td>${file.fileSize ?: 0} bytes</td><td>${file.version ?: '—'}</td><td><a class="sa-btn" href="${request.contextPath}/attachment/downloadBinAttachment/${file.id}">Download</a></td></tr></g:each>
<g:if test="${!attachmentFiles}"><tr><td colspan="5">No active files found.</td></tr></g:if>
</tbody></table>
<div class="sa-pager"><g:if test="${attachmentPage>0}"><a class="sa-btn" href="${request.contextPath}/serverAdmin/attachmentFiles?page=${attachmentPage-1}">Previous</a></g:if>
<g:if test="${attachmentFiles?.size()>=30}"><a class="sa-btn" href="${request.contextPath}/serverAdmin/attachmentFiles?page=${attachmentPage+1}">Next</a></g:if></div>
</div></section></g:elseif>
<g:elseif test="${tab=='attachmentTagged'}">
<section class="sa-card"><h2>Tagged Files</h2><div class="sa-body">
<div class="sa-tag-groups"><g:each in="${attachmentGroups}" var="group"><a class="sa-btn ${attachmentGroup==group?'sa-primary':''}" href="${request.contextPath}/serverAdmin/attachmentTagged?group=${group.toString().encodeAsURL()}">${group.toString().encodeAsHTML()}</a></g:each></div>
<g:if test="${attachmentGroup}"><div class="sa-tag-layout"><div><h3>Tags</h3>
<g:each in="${attachmentTerms}" var="term"><a class="sa-tag-item ${attachmentSelectedTerm?.id==term.id?'sa-selected':''}" href="${request.contextPath}/serverAdmin/attachmentTagged?group=${attachmentGroup.toString().encodeAsURL()}&amp;termId=${term.id}">${term.name?.encodeAsHTML()}</a></g:each>
<g:if test="${!attachmentTerms}"><p>No tags in this group.</p></g:if></div><div><h3>${attachmentSelectedTerm ? 'Files: '+attachmentSelectedTerm.name : 'Select a tag'}</h3>
<g:if test="${attachmentSelectedTerm}"><table class="sa-table"><thead><tr><th>File</th><th>Action</th></tr></thead><tbody>
<g:each in="${attachmentTaggedFiles}" var="file"><tr><td>${file.originalName?.encodeAsHTML()}</td><td><a class="sa-btn" href="${request.contextPath}/attachment/downloadBinAttachment/${file.id}">Download</a></td></tr></g:each>
<g:if test="${!attachmentTaggedFiles}"><tr><td colspan="2">No files assigned to this tag.</td></tr></g:if></tbody></table></g:if>
</div></div></g:if></div></section></g:elseif>
<g:elseif test="${tab=='attachmentTerms'}">
<section class="sa-card"><h2>Terms</h2><div class="sa-body">
<g:if test="${flash.message}"><p class="sa-notice">${flash.message.encodeAsHTML()}</p></g:if>
<g:if test="${flash.error}"><p class="sa-error">${flash.error.encodeAsHTML()}</p></g:if>
<div class="sa-term-filter"><label for="saTermGroup">Tag group</label>
<select id="saTermGroup" onchange="window.location.href=this.value">
<option value="${request.contextPath}/serverAdmin/attachmentTerms">All Groups</option>
<g:each in="${attachmentGroups}" var="group"><option value="${request.contextPath}/serverAdmin/attachmentTerms?group=${group.toString().encodeAsURL()}" ${attachmentGroup==group?'selected':''}>${group.toString().encodeAsHTML()}</option></g:each>
</select></div>
<div class="sa-term-grid">
<div><h3>Tag hierarchy</h3><div class="sa-term-tree" role="tree">
<g:each in="${attachmentTermRows}" var="row"><div class="sa-term-node" role="treeitem" style="--depth:${Math.min(row.depth,20)}">
<span class="sa-term-branch">${row.depth>0?'↳':'●'}</span>
<span>${row.term.name?.encodeAsHTML()}</span>
<g:if test="${isAdmin}"><a class="sa-term-edit" href="${request.contextPath}/serverAdmin/attachmentTerms?${attachmentGroup ? 'group=' + attachmentGroup.toString().encodeAsURL() + '&amp;' : ''}editId=${row.term.id}">Edit</a></g:if>
</div></g:each>
<g:if test="${!attachmentTermRows}"><p>No tags found.</p></g:if>
</div></div>
<g:if test="${isAdmin}"><div class="sa-term-editor">
<h3>${attachmentEditTerm?'Edit tag':'Create tag'}</h3>
<form method="post" action="${request.contextPath}/serverAdmin/attachmentSaveTerm">
<input type="hidden" name="returnAll" value="${!attachmentGroup}" />
<g:if test="${attachmentEditTerm}"><input type="hidden" name="group" value="${attachmentEditTerm.termGroupConfig.toString().encodeAsHTML()}" /></g:if>
<g:else><label>Tag group</label><select name="group" id="saEditTermGroup" required><option value="">Select a group</option><g:each in="${attachmentGroups}" var="g"><option value="${g.toString().encodeAsHTML()}" ${attachmentGroup==g?'selected':''}>${g.toString().encodeAsHTML()}</option></g:each></select></g:else>
<g:if test="${attachmentEditTerm}"><input type="hidden" name="id" value="${attachmentEditTerm.id}" /></g:if>
<label>Tag name</label><input name="name" required value="${attachmentEditTerm?.name?.encodeAsHTML() ?: ''}" placeholder="e.g. ENGINEERING" />
<label>Parent tag</label><select name="parentId"><option value="">— Root (no parent) —</option>
<g:each in="${attachmentTermRows}" var="row"><g:if test="${row.term.id != attachmentEditTerm?.id}">
<option value="${row.term.id}" data-group="${row.term.termGroupConfig.toString().encodeAsHTML()}" ${attachmentEditTerm?.parent?.id==row.term.id?'selected':''}>${'— ' * Math.min(row.depth,12)}${row.term.name?.encodeAsHTML()}</option>
</g:if></g:each></select>
<button type="submit" class="sa-btn sa-primary">${attachmentEditTerm?'Save Changes':'Create Tag'}</button>
<g:if test="${attachmentEditTerm}"><a class="sa-btn" href="${request.contextPath}/serverAdmin/attachmentTerms${attachmentGroup ? '?group=' + attachmentGroup.toString().encodeAsURL() : ''}">Cancel</a></g:if>
</form>
<hr/><h3>Import tags from CSV</h3>
<p class="sa-muted">UTF-8 CSV with headers <code>name,parent</code>. Leave parent empty for root tags. Existing names are updated; missing tags are created.</p>
<form method="post" enctype="multipart/form-data" action="${request.contextPath}/serverAdmin/attachmentImportTermsCsv">
<label>Import into group</label><select name="group" required><option value="">Select a group</option><g:each in="${attachmentGroups}" var="g"><option value="${g.toString().encodeAsHTML()}" ${attachmentGroup==g?'selected':''}>${g.toString().encodeAsHTML()}</option></g:each></select>
<input type="file" name="file" accept=".csv,text/csv" required />
<button type="submit" class="sa-btn">Import CSV</button>
</form></div></g:if>
</div>
<script>
(function(){
  var group = document.getElementById('saEditTermGroup');
  var parent = document.querySelector('.sa-term-editor select[name="parentId"]');
  if (!parent) return;
  function refresh(){
    var selected = group ? group.value : '${attachmentEditTerm?.termGroupConfig?.toString() ?: attachmentGroup?.toString() ?: ''}';
    Array.prototype.forEach.call(parent.options, function(o){
      if (!o.value) return;
      o.hidden = o.disabled = !selected || o.getAttribute('data-group') !== selected;
      if (o.disabled && o.selected) parent.value = '';
    });
  }
  if (group) group.addEventListener('change', refresh);
  refresh();
})();
</script>
</div></section></g:elseif>
</main>
</main>
</div>
<g:render template="/shared/pmShellScript"/>
</div>
