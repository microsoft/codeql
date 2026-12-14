using System;

namespace Test
{
    public class Logger
    {
        public void Log(string message)
        {
            Console.WriteLine(message);
        }
    }

    public class Service
    {
        private readonly Logger logger = new Logger();

        public void Run()
        {
            Helper();
        }

        private void Helper()
        {
            logger.Log("hello");
        }

        public int Safe(int x)
        {
            return x + 1;
        }
    }
}
