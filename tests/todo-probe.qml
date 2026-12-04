// Copy into a TEMPORARY staged vendor/ii directory before running with qs -p.
// Never add probe APIs to the production entrypoint.
import QtQuick
import Quickshell
import qs.services

ShellRoot {
    id: root
    property int phase: 0
    property var todoService: Todo
    property string marker: "IIPluginTodoSmoke"
    function require(ok, message) {
        if (!ok) {
            console.error("TODO_PROBE_FAIL: " + message);
            Qt.exit(1);
        }
    }
    Timer {
        interval: 300
        running: true
        repeat: true
        onTriggered: {
            if (root.phase === 0) {
                if (Quickshell.env("II_TODO_PROBE_READ_ONLY") === "1") {
                    root.require(Todo.list.length === 1 && Todo.list[0].content === root.marker && Todo.list[0].done === false, "Restart did not restore saved item");
                    console.log("TODO_PROBE_RESTART_PASS");
                    Qt.quit();
                    return;
                }
                root.require(Todo.list.length === 0, "Probe requires an empty isolated Todo profile");
                Todo.addTask(root.marker);
                Todo.addTask("remove-this-test-task");
                root.require(Todo.list.length === 2, "addTask");
                Todo.markDone(0);
                root.require(Todo.list[0].done === true, "markDone");
                Todo.markUnfinished(0);
                root.require(Todo.list[0].done === false, "markUnfinished");
                Todo.deleteItem(1);
                root.require(Todo.list.length === 1, "deleteItem");
            } else if (root.phase === 1) {
                Todo.list = [];
                Todo.refresh();
            } else {
                root.require(Todo.list.length === 1 && Todo.list[0].content === root.marker && Todo.list[0].done === false, "FileView refresh persistence");
                console.log("TODO_PROBE_CRUD_PASS");
                Qt.quit();
            }
            root.phase++;
        }
    }
}
