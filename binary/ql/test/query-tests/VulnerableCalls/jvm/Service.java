package test;

public class Service {
    private final Logger logger = new Logger();

    public void run() {
        helper();
    }

    private void helper() {
        logger.log("hello");
    }

    public int safe(int x) {
        return x + 1;
    }
}

class Logger {
    public void log(String message) {
        System.out.println(message);
    }
}
