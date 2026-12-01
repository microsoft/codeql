import java.io.File;
import java.io.IOException;
import java.util.function.BiFunction;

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

    static File whileLoop(String path, String base) throws IOException {
        File directory = new File(base).getCanonicalFile();
        File candidate = new File(path).getCanonicalFile();
        File parent = candidate.getParentFile();
        while (parent != null) {
            if (parent.equals(directory))
                return candidate;
            parent = parent.getParentFile();
        }
        return null;
    }

    static <T> File genericLoop(String path, String base) throws IOException {
        File directory = new File(base).getCanonicalFile();
        File candidate = new File(path).getCanonicalFile();
        for (File parent = candidate.getParentFile(); parent != null; parent = parent.getParentFile()) {
            if (directory.equals(parent))
                return candidate;
        }
        return null;
    }

    static void safe() throws IOException {
        File file = descendant(source(), "/srv/data");
        if (file != null)
            sink(file); // Safe: a strict canonical descendant, possibly nested.
        sink(whileLoop(source(), "/srv/data")); // Safe: equivalent while loop.
        sink(AncestorLoop.<String>genericLoop(source(), "/srv/data")); // Safe
        BiFunction<String, String, File> resolve = AncestorLoop::descendant;
        sink(resolve.apply(source(), "/srv/data")); // Safe
    }

    static void untrustedDirectory() throws IOException {
        sink(descendant("/srv/data/fixed", source())); // $ hasTaintFlow
        sink(descendant(source(), source())); // $ hasTaintFlow
        sink(whileLoop("/srv/data/fixed", source())); // $ hasTaintFlow
        sink(AncestorLoop.<String>genericLoop("/srv/data/fixed", source())); // $ hasTaintFlow
        BiFunction<String, String, File> resolve = AncestorLoop::descendant;
        sink(resolve.apply("/srv/data/fixed", source())); // $ hasTaintFlow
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

    static File failure(String path, String base) throws IOException {
        File directory = new File(base).getCanonicalFile();
        File candidate = new File(path).getCanonicalFile();
        for (File parent = candidate.getParentFile(); parent != null; parent = parent.getParentFile()) {
            if (!directory.equals(parent))
                return candidate;
        }
        return null;
    }

    static File injectedParent(String path, String base, boolean inject) throws IOException {
        File directory = new File(base).getCanonicalFile();
        File candidate = new File(path).getCanonicalFile();
        for (File parent = candidate.getParentFile(); parent != null; parent = parent.getParentFile()) {
            if (inject)
                parent = directory;
            if (directory.equals(parent))
                return candidate;
        }
        return null;
    }

    static File resetOnBackedge(String path, String base, boolean inject) throws IOException {
        File directory = new File(base).getCanonicalFile();
        File candidate = new File(path).getCanonicalFile();
        File parent = candidate.getParentFile();
        while (parent != null) {
            if (directory.equals(parent))
                return candidate;
            if (inject)
                parent = directory;
            else
                parent = parent.getParentFile();
        }
        return null;
    }

    static File wrongCandidate(String path, String base) throws IOException {
        File directory = new File(base).getCanonicalFile();
        File candidate = new File(path).getCanonicalFile();
        File other = new File(directory, "fixed").getCanonicalFile();
        for (File parent = other.getParentFile(); parent != null; parent = parent.getParentFile()) {
            if (directory.equals(parent))
                return candidate;
        }
        return null;
    }

    static File reassigned(String path, String base) throws IOException {
        File directory = new File(base).getCanonicalFile();
        File candidate = new File(directory, "fixed").getCanonicalFile();
        for (File parent = candidate.getParentFile(); parent != null; parent = parent.getParentFile()) {
            if (directory.equals(parent)) {
                candidate = new File(path).getCanonicalFile();
                return candidate;
            }
        }
        return null;
    }

    static File lexical(String path, String base) {
        File directory = new File(base);
        File candidate = new File(path);
        for (File parent = candidate.getParentFile(); parent != null; parent = parent.getParentFile()) {
            if (directory.equals(parent))
                return candidate;
        }
        return null;
    }

    static File noGuard(String path, String base) throws IOException {
        File directory = new File(base).getCanonicalFile();
        File candidate = new File(path).getCanonicalFile();
        for (File parent = candidate.getParentFile(); parent != null; parent = parent.getParentFile()) {
            directory.equals(parent);
            return candidate;
        }
        return null;
    }

    static File siblingPrefix(String path, String base) throws IOException {
        File directory = new File(base).getCanonicalFile();
        File candidate = new File(path).getCanonicalFile();
        for (File parent = candidate.getParentFile(); parent != null; parent = parent.getParentFile()) {
            if (parent.toString().startsWith(directory.toString()))
                return candidate;
        }
        return null;
    }

    static File derivedDirectory(String path) throws IOException {
        File candidate = new File(path).getCanonicalFile();
        File directory = candidate.getParentFile().getCanonicalFile();
        for (File parent = candidate.getParentFile(); parent != null; parent = parent.getParentFile()) {
            if (directory.equals(parent))
                return candidate;
        }
        return null;
    }

    static void unsafe() throws IOException {
        sink(fallthrough(source(), "/srv/data")); // $ hasTaintFlow
        sink(failure(source(), "/srv/data")); // $ hasTaintFlow
        sink(injectedParent(source(), "/srv/data", true)); // $ hasTaintFlow
        sink(resetOnBackedge(source(), "/srv/data", true)); // $ hasTaintFlow
        sink(wrongCandidate(source(), "/srv/data")); // $ hasTaintFlow
        sink(reassigned(source(), "/srv/data")); // $ hasTaintFlow
        sink(lexical(source(), "/srv/data")); // $ hasTaintFlow
        sink(noGuard(source(), "/srv/data")); // $ hasTaintFlow
        // Existing prefix sanitizers accept this; parent-walking recognition must not expand it.
        sink(siblingPrefix(source(), "/srv/data")); // $ MISSING: hasTaintFlow
        sink(derivedDirectory(source())); // $ hasTaintFlow
    }
}
