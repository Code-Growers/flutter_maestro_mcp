# Example App for Flutter Maestro MCP

This is a standard Flutter counter app instrumented with `TestHooks` to simulate the behavior required by the Flutter Maestro MCP server. It allows you to test the MCP server's functionality (inspecting UI, tapping, entering text) without needing a full Maestro setup or a real device driver.

## How to Test Locally

### 1. Run using VS Code (Recommended)

1. Open the repository in VS Code.
2. Go to the **Run and Debug** view (Cmd+Shift+D).
3. Select **"Flutter Example App"** from the dropdown and press Play.
   - This launches the app on your selected device (check the bottom right status bar).
   - Wait for the app to start.
4. Copy the VM Service URI from the **Debug Console** (e.g., `ws://127.0.0.1:54321/AbCdEfGhIjK=/ws`).

Or just use `flutter run`

### 2. Configure the MCP Server

Ensure your MCP client (VS Code, Claude Desktop, etc.) is configured to use the `flutter_maestro_mcp` server.

**Debugging the Server:**

1. In the **Run and Debug** view, select **"MCP Server"**.
2. Press Play to start the server in debug mode.
3. This is useful if you are developing the server itself.

**Connecting from an Agent:**

1. Configure your agent to run the server script:

   ```json
   {
     "mcpServers": {
       "flutter-maestro": {
         "command": "dart",
         "args": [
           "/absolute/path/to/flutter_maestro_mcp/bin/flutter_maestro_mcp.dart"
         ]
       }
     }
   }
   ```

### 3. Connect and Test

1. **Connect**: In your MCP client, ask the agent to "Connect to the running Flutter app". Provide the URI you copied from step 1.
   - _Tip:_ You can usually paste the HTTP link directly, or convert it to WebSocket (e.g., `ws://127.0.0.1:54321/AbCdEfGhIjK=/ws`).
2. **Inspect UI**: Ask the agent to "Inspect the UI". You should see a JSON representation of the counter app (Text widgets, FloatingActionButton).
3. **Interact**: Ask the agent to "Tap the increment button".
   - Look at the terminal where `flutter run` is running. You should see a log message: `TestHooks: Tap request received: {...}`.

## What is `TestHooks`?

The `lib/test_hooks.dart` file registers custom VM Service extensions (`ext.flutter.maestro_mcp.*`). These extensions mock the responses that would normally come from the Maestro driver or the accessibility bridge, allowing for isolated testing of the MCP server logic.
