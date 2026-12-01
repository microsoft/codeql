import java.io.File;
import java.io.IOException;

class DirectParent {
    static String source() { return null; }
    static void sink(Object value) {}

    static File child(String base, String name) {
        final File directory;
        final File candidate;
        try {
            directory = new File(base).getCanonicalFile();
            candidate = new File(directory, name).getCanonicalFile();
        } catch (IOException ex) {
            return null;
        }
        if (!directory.equals(candidate.getParentFile()))
            return null;
        return candidate;
    }

    static File unchecked(String base, String name) throws IOException {
        File directory = new File(base).getCanonicalFile();
        File candidate = new File(directory, name).getCanonicalFile();
        return candidate;
    }

    static void test() throws IOException {
        File file = child("/srv/data", source());
        if (file != null)
            sink(file); // Safe: the canonical parent must match the allowed directory.
        sink(unchecked("/srv/data", source())); // $ hasTaintFlow
        sink(child(source(), "fixed")); // $ hasTaintFlow
    }
}
