// ImportJavaPrefs.java
// Imports a Java preferences XML file into the current user's preferences.
// Compiled at image build time; run with: java -cp /opt/qupath-prefs ImportJavaPrefs prefs.xml
import java.io.BufferedInputStream;
import java.io.FileInputStream;
import java.io.InputStream;
import java.util.prefs.Preferences;

public class ImportJavaPrefs {
    public static void main(String[] args) throws Exception {
        if (args.length != 1) {
            System.err.println("Usage: java -cp <dir> ImportJavaPrefs prefs.xml");
            System.exit(1);
        }

        try (InputStream in = new BufferedInputStream(new FileInputStream(args[0]))) {
            Preferences.importPreferences(in);
        }

        Preferences.userRoot().flush();
    }
}