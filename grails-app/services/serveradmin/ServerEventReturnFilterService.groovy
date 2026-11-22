package serveradmin

import java.nio.file.*
import java.util.zip.*

class ServerEventReturnFilterService {
    static Set<String> parse(String value) {
        Set<String> result = new LinkedHashSet<>()
        (value ?: '').split(/[,\s;]+/).each { raw ->
            String ext = raw.trim().toLowerCase(Locale.ROOT).replaceFirst(/^\*?\./, '')
            if (ext && !(ext ==~ /[a-z0-9]{1,20}/)) throw new IllegalArgumentException('Invalid extension: ' + raw)
            if (ext) result.add(ext)
        }
        return result
    }

    String current() { ServerEventReturnFilter.get(1L)?.extensions ?: 'log,pyc' }

    synchronized void save(String value) {
        Set<String> extensions = parse(value)
        ServerEventReturnFilter config = ServerEventReturnFilter.get(1L)
        if (!config) config = new ServerEventReturnFilter(id:1L)
        config.extensions = extensions.join(',')
        config.save(failOnError:true, flush:true)
    }

    /** Produce a filtered copy for Event Manager routing, retaining the original result ZIP. */
    Path filteredCopy(Path source) {
        Set<String> excluded = parse(current())
        Path output = Files.createTempFile('event-return-filter-', '.zip')
        try {
            ZipFile input = new ZipFile(source.toFile())
            try {
                ZipOutputStream target = new ZipOutputStream(Files.newOutputStream(output))
                try {
                    def entries = input.entries()
                    while (entries.hasMoreElements()) {
                        ZipEntry entry = entries.nextElement()
                        String basename = entry.name.tokenize('/').last() ?: ''
                        String extension = basename.contains('.') ? basename.substring(basename.lastIndexOf('.') + 1).toLowerCase(Locale.ROOT) : ''
                        if (!entry.directory && excluded.contains(extension)) continue
                        target.putNextEntry(new ZipEntry(entry.name))
                        if (!entry.directory) input.getInputStream(entry).withCloseable { stream ->
                            byte[] buffer = new byte[65536]
                            int count
                            while ((count = stream.read(buffer)) != -1) target.write(buffer, 0, count)
                        }
                        target.closeEntry()
                    }
                } finally { target.close() }
            } finally { input.close() }
            return output
        } catch (Exception ex) {
            Files.deleteIfExists(output)
            throw ex
        }
    }
}
