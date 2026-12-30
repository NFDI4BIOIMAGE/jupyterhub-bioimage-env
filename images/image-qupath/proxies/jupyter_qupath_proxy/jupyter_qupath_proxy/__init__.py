
import os
import subprocess

# Launcher: imports default prefs (first start), sets JVM options, then starts QuPath
QUPATH_LAUNCHER = "/usr/local/bin/start_qupath.sh"
GROOVY_SCRIPT = "/opt/script.groovy"


def setup_qupath():
    def _qupath_command(port):
        # 1. Headless run of the groovy script, AFTER the preference import
        #    (start_qupath.sh passes "script ... --save" on to QuPath).
        #    Output goes to a log file; the timeout prevents a hanging
        #    QuPath from blocking the Jupyter server.
        log_file = os.path.expanduser("~/.local/state/qupath/startup-script.log")
        os.makedirs(os.path.dirname(log_file), exist_ok=True)
        try:
            with open(log_file, "w") as log:
                subprocess.run(
                    [QUPATH_LAUNCHER, "script", GROOVY_SCRIPT, "--save"],
                    stdout=log, stderr=subprocess.STDOUT,
                    timeout=90, check=False,
                )
        except subprocess.TimeoutExpired:
            pass  # start the GUI anyway; see the log file

        # 2. QuPath GUI in VNC, via the launcher
        return ["/usr/bin/startvnc", str(port), "22", QUPATH_LAUNCHER]

    return {
        'command': _qupath_command,
        'environment': {},
        'timeout': 120,
        'launcher_entry': {
            'title': 'QuPath',
            # 'category': 'X11 Applications',
            'icon_path': os.path.join(os.path.dirname(os.path.abspath(__file__)), 'icons', 'qupath.svg')
        }
    }