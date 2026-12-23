import java.io.File;
import java.io.IOException;

class AncestorLoop {
    static String source() { return null; }
    static void sink(Object value) {}

    static File descendant(String path, String base) {
        try {
            File directory = new File(base).getCanonicalFile();
            File candidate = new File(path).getCanonicalFile();
            for (File parent = candidate.getParentFile(); parent != null; parent = parent.getParentFile()) {
                if (directory.equals(parent)) {
                    return candidate;
                }
            }
            return null;
        } catch (IOException ex) {
            return null;
        }
    }

    static File fallthrough(String path, String base) throws IOException {
        File directory = new File(base).getCanonicalFile();
        File candidate = new File(path).getCanonicalFile();
        for (File parent = candidate.getParentFile(); parent != null; parent = parent.getParentFile()) {
            if (directory.equals(parent))
                return candidate;
        }
        return candidate;
    }

    static void test() throws IOException {
        File file = descendant(source(), "/srv/data");
        if (file != null)
            sink(file); // Safe: a canonical ancestor must match the allowed directory.
        sink(fallthrough(source(), "/srv/data")); // $ hasTaintFlow
        sink(descendant("/srv/data/fixed", source())); // $ hasTaintFlow
    }
}
