import com.sun.net.httpserver.HttpExchange;
import com.sun.net.httpserver.HttpServer;

import java.io.BufferedReader;
import java.io.IOException;
import java.io.InputStreamReader;
import java.io.OutputStream;
import java.net.InetSocketAddress;
import java.nio.charset.StandardCharsets;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;

public class SystemMonitorServer {

    private static volatile String latestStatsJson =
            "{\"status\":\"waiting_for_monitor\"}";

    public static void main(String[] args) throws IOException {
        String monitorPath = "..\\monitor.exe";

        startMonitorReader(monitorPath);

        HttpServer server = HttpServer.create(
                new InetSocketAddress("0.0.0.0", 8080),
                0
        );

        server.createContext("/api/stats", SystemMonitorServer::handleStats);
        server.createContext("/", SystemMonitorServer::handleHome);

        ExecutorService executor = Executors.newFixedThreadPool(4);
        server.setExecutor(executor);
        server.start();

        System.out.println("System Hardware Monitor server is running.");
        System.out.println("Open on this laptop: http://localhost:8080/api/stats");
        System.out.println("Press Ctrl + C to stop the server.");
    }

    private static void startMonitorReader(String monitorPath) {
        Thread monitorThread = new Thread(() -> {
            try {
                ProcessBuilder processBuilder =
                        new ProcessBuilder(monitorPath);

                processBuilder.redirectErrorStream(true);

                Process monitorProcess = processBuilder.start();

                try (BufferedReader reader = new BufferedReader(
                        new InputStreamReader(
                                monitorProcess.getInputStream(),
                                StandardCharsets.UTF_8
                        )
                )) {
                    String line;

                    while ((line = reader.readLine()) != null) {
                        line = line.trim();

                        if (line.startsWith("{") && line.endsWith("}")) {
                            latestStatsJson = line;
                            System.out.println("Monitor: " + line);
                        } else {
                            System.err.println("Monitor output ignored: " + line);
                        }
                    }
                }

                int exitCode = monitorProcess.waitFor();
                latestStatsJson =
                        "{\"status\":\"monitor_stopped\",\"exitCode\":" +
                        exitCode + "}";

            } catch (IOException e) {
                latestStatsJson =
                        "{\"status\":\"monitor_error\",\"message\":\"" +
                        escapeJson(e.getMessage()) + "\"}";

                System.err.println("Could not start monitor.exe: " + e.getMessage());

            } catch (InterruptedException e) {
                Thread.currentThread().interrupt();
                latestStatsJson = "{\"status\":\"monitor_reader_interrupted\"}";
            }
        });

        monitorThread.setDaemon(true);
        monitorThread.start();
    }

    private static void handleStats(HttpExchange exchange) throws IOException {
        addCorsHeaders(exchange);
        sendResponse(exchange, 200, latestStatsJson, "application/json");
    }

    private static void handleHome(HttpExchange exchange) throws IOException {
        addCorsHeaders(exchange);

        String message =
                "{\"message\":\"System Hardware Monitor API is running.\"," +
                "\"endpoint\":\"/api/stats\"}";

        sendResponse(exchange, 200, message, "application/json");
    }

    private static void addCorsHeaders(HttpExchange exchange) {
        exchange.getResponseHeaders().set(
                "Access-Control-Allow-Origin",
                "*"
        );
    }

    private static void sendResponse(
            HttpExchange exchange,
            int statusCode,
            String response,
            String contentType
    ) throws IOException {
        byte[] bytes = response.getBytes(StandardCharsets.UTF_8);

        exchange.getResponseHeaders().set(
                "Content-Type",
                contentType + "; charset=utf-8"
        );

        exchange.sendResponseHeaders(statusCode, bytes.length);

        try (OutputStream outputStream = exchange.getResponseBody()) {
            outputStream.write(bytes);
        }
    }

    private static String escapeJson(String text) {
        if (text == null) {
            return "Unknown error";
        }

        return text
                .replace("\\", "\\\\")
                .replace("\"", "\\\"");
    }
}