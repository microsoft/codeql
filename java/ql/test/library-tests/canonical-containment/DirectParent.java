import java.io.File;
import java.io.IOException;

class DirectParent {
    static String source() { return null; }
    static void sink(Object value) {}

    static File child(String base, String name) throws IOException {
        File directory = new File(base).getCanonicalFile();
        File candidate = new File(directory, name).getCanonicalFile();
        if (!directory.equals(candidate.getParentFile()))
            return null;
        return candidate;
    }

    static File reversed(String base, String name) throws IOException {
        final File directory;
        final File candidate;
        try {
            directory = new File(base).getCanonicalFile();
            candidate = new File(directory, name).getCanonicalFile();
        } catch (IOException ex) {
            return null;
        }
        if (candidate.getParentFile().equals(directory)) {
            return candidate;
        }
        return null;
    }

    static void safe() throws IOException {
        File file = child("/srv/data", source());
        if (file != null)
            sink(file); // Safe: only the canonical direct child is returned.
        File other = reversed("/srv/data", source());
        if (other != null)
            sink(other); // Safe: reversed equality and failure returning null.
    }

    static void untrustedDirectory() throws IOException {
        sink(child(source(), "fixed")); // $ hasTaintFlow
        sink(child(source(), source())); // $ hasTaintFlow
        sink(reversed(source(), "fixed")); // $ hasTaintFlow
    }

    static File normalizedOnly(String base, String name) throws IOException {
        File directory = new File(base).getCanonicalFile();
        File candidate = new File(directory, name).getCanonicalFile();
        return candidate;
    }

    static File failure(String base, String name) throws IOException {
        File directory = new File(base).getCanonicalFile();
        File candidate = new File(directory, name).getCanonicalFile();
        if (!directory.equals(candidate.getParentFile()))
            return candidate;
        return null;
    }

    static File ignored(String base, String name) throws IOException {
        File directory = new File(base).getCanonicalFile();
        File candidate = new File(directory, name).getCanonicalFile();
        directory.equals(candidate.getParentFile());
        return candidate;
    }

    static File fallthrough(String base, String name) throws IOException {
        File directory = new File(base).getCanonicalFile();
        File candidate = new File(directory, name).getCanonicalFile();
        if (directory.equals(candidate.getParentFile()))
            return candidate;
        return candidate;
    }

    static File lexical(String base, String name) {
        File directory = new File(base);
        // A lexical direct child can be a symlink to a file outside directory.
        File candidate = new File(directory, name);
        if (!directory.equals(candidate.getParentFile()))
            return null;
        return candidate;
    }

    static File wrongCandidate(String base, String name) throws IOException {
        File directory = new File(base).getCanonicalFile();
        File checked = new File(directory, "fixed").getCanonicalFile();
        File candidate = new File(directory, name).getCanonicalFile();
        if (!directory.equals(checked.getParentFile()))
            return null;
        return candidate;
    }

    static File reassigned(String base, String name) throws IOException {
        File directory = new File(base).getCanonicalFile();
        File candidate = new File(directory, "fixed").getCanonicalFile();
        if (!directory.equals(candidate.getParentFile()))
            return null;
        candidate = new File(name).getCanonicalFile();
        return candidate;
    }

    static File merged(String base, String name, boolean choose) throws IOException {
        File directory = new File(base).getCanonicalFile();
        File candidate = new File(directory, name).getCanonicalFile();
        if (!directory.equals(candidate.getParentFile()))
            return null;
        if (choose)
            candidate = new File(name).getCanonicalFile();
        return candidate;
    }

    static File derivedDirectory(String name) throws IOException {
        File directory = new File(name).getCanonicalFile();
        File candidate = new File(directory, "fixed").getCanonicalFile();
        if (!directory.equals(candidate.getParentFile()))
            return null;
        return candidate;
    }

    static File directoryFromCandidate(String name) throws IOException {
        File candidate = new File(name).getCanonicalFile();
        File directory = candidate.getParentFile().getCanonicalFile();
        if (!directory.equals(candidate.getParentFile()))
            return null;
        return candidate;
    }

    static void unsafe() throws IOException {
        sink(normalizedOnly("/srv/data", source())); // $ hasTaintFlow
        sink(failure("/srv/data", source())); // $ hasTaintFlow
        sink(ignored("/srv/data", source())); // $ hasTaintFlow
        sink(fallthrough("/srv/data", source())); // $ hasTaintFlow
        sink(lexical("/srv/data", source())); // $ hasTaintFlow
        sink(wrongCandidate("/srv/data", source())); // $ hasTaintFlow
        sink(reassigned("/srv/data", source())); // $ hasTaintFlow
        sink(merged("/srv/data", source(), true)); // $ hasTaintFlow
        sink(derivedDirectory(source())); // $ hasTaintFlow
        sink(directoryFromCandidate(source())); // $ hasTaintFlow
    }
}
