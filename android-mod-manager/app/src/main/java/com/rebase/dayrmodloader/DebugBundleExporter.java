package com.rebase.dayrmodloader;

import android.content.Context;
import android.content.pm.PackageInfo;
import android.os.Build;

import org.json.JSONArray;
import org.json.JSONObject;

import java.io.ByteArrayOutputStream;
import java.io.File;
import java.io.FileInputStream;
import java.io.IOException;
import java.io.OutputStream;
import java.nio.charset.StandardCharsets;
import java.text.SimpleDateFormat;
import java.util.ArrayDeque;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.Collections;
import java.util.Date;
import java.util.List;
import java.util.Locale;
import java.util.zip.ZipEntry;
import java.util.zip.ZipOutputStream;

public final class DebugBundleExporter {
    private static final int MAX_EVENTS = 300;
    private static final ArrayDeque<String> EVENT_RING = new ArrayDeque<>();

    private DebugBundleExporter() {}

    public static void logEvent(String message) {
        if (message == null) return;
        String ts = new SimpleDateFormat("HH:mm:ss", Locale.US).format(new Date());
        String line = "[" + ts + "] " + message.trim();
        synchronized (EVENT_RING) {
            if (EVENT_RING.size() >= MAX_EVENTS) {
                EVENT_RING.removeFirst();
            }
            EVENT_RING.addLast(line);
        }
    }

    public static String dumpEvents() {
        StringBuilder sb = new StringBuilder();
        synchronized (EVENT_RING) {
            for (String s : EVENT_RING) {
                sb.append(s).append('\n');
            }
        }
        return sb.length() == 0 ? "(no manager session events recorded yet)\n" : sb.toString();
    }

    private static final class ModFolderStats {
        int fileCount = 0;
        long totalBytes = 0L;
        final List<String> luaFiles = new ArrayList<>();
        boolean hasBytecodeCache = false;
    }

    private static void collectStats(File root, File cur, ModFolderStats out) {
        File[] list = cur.listFiles();
        if (list == null) return;
        Arrays.sort(list, (a, b) -> a.getName().compareTo(b.getName()));
        String rootPath = root.getAbsolutePath();
        for (File f : list) {
            String name = f.getName();
            if (".dayr_cache.lu".equals(name)) {
                out.hasBytecodeCache = true;
            }
            if (name.startsWith(".")) {
                continue;
            }
            if (f.isDirectory()) {
                collectStats(root, f, out);
            } else if (f.isFile()) {
                out.fileCount++;
                out.totalBytes += f.length();
                String abs = f.getAbsolutePath();
                String rel = abs.startsWith(rootPath + File.separator)
                        ? abs.substring(rootPath.length() + 1).replace('\\', '/')
                        : name;
                if (rel.toLowerCase(Locale.ROOT).endsWith(".lua")) {
                    out.luaFiles.add(rel);
                }
            }
        }
    }

    private static String buildSummaryHeader(
            Context ctx,
            ModStore modStore,
            TargetAppInspector.InspectionResult appInfo,
            List<ModEntry> mods) {
        StringBuilder sb = new StringBuilder();
        String nowIso = new SimpleDateFormat("yyyy-MM-dd HH:mm:ss Z", Locale.US).format(new Date());
        String appVer = "unknown";
        long appCode = -1L;
        try {
            PackageInfo pi = ctx.getPackageManager().getPackageInfo(ctx.getPackageName(), 0);
            if (pi != null) {
                if (pi.versionName != null) appVer = pi.versionName;
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                    appCode = pi.getLongVersionCode();
                } else {
                    @SuppressWarnings("deprecation")
                    int vc = pi.versionCode;
                    appCode = vc;
                }
            }
        } catch (Exception ignored) {
        }

        int enabled = 0;
        for (ModEntry m : mods) {
            if (m.enabled) enabled++;
        }

        sb.append("=== GEIGER MOD LOADER ANDROID DEBUG BUNDLE ===\n");
        sb.append("Generated: ").append(nowIso).append('\n');
        sb.append("Manager App: v").append(appVer).append(" (versionCode=").append(appCode).append(")\n");
        sb.append("Device: ").append(Build.MANUFACTURER).append(' ').append(Build.MODEL)
                .append(" | Android ").append(Build.VERSION.RELEASE)
                .append(" (SDK ").append(Build.VERSION.SDK_INT).append(")\n");
        if (Build.SUPPORTED_ABIS != null && Build.SUPPORTED_ABIS.length > 0) {
            sb.append("ABIs: ").append(String.join(", ", Build.SUPPORTED_ABIS)).append('\n');
        }
        if (appInfo != null) {
            sb.append("Target Game: ").append(appInfo.targetPackage)
                    .append(" | version=").append(appInfo.versionName != null ? appInfo.versionName : "none")
                    .append(" | status=").append(appInfo.status)
                    .append('\n');
        }
        sb.append("High RAM Mode: ").append(Strings.getHighRamModeOption(ctx)).append('\n');
        sb.append("Mods Root: ").append(modStore.getModsRoot().getAbsolutePath()).append('\n');
        sb.append("Installed Mods: ").append(mods.size()).append(" total, ")
                .append(enabled).append(" enabled, ")
                .append(mods.size() - enabled).append(" disabled\n");
        return sb.toString();
    }

    private static String buildInstalledModsText(ModStore modStore, List<ModEntry> mods) {
        StringBuilder sb = new StringBuilder();
        File root = modStore.getModsRoot();
        for (ModEntry m : mods) {
            File modPath = new File(root, m.storageName);
            ModFolderStats st = new ModFolderStats();
            if (m.kind == ModEntry.Kind.FOLDER_LUA && modPath.isDirectory()) {
                collectStats(modPath, modPath, st);
            } else if (modPath.isFile()) {
                st.fileCount = 1;
                st.totalBytes = modPath.length();
            }
            Collections.sort(st.luaFiles);
            sb.append(m.enabled ? "[ON ] " : "[OFF] ")
                    .append(m.id)
                    .append(" v").append(m.version)
                    .append(" (").append(m.kind == ModEntry.Kind.FOLDER_LUA ? "folder" : "json").append(')')
                    .append(" | files=").append(st.fileCount)
                    .append(" | size=").append(String.format(Locale.US, "%.1f KB", st.totalBytes / 1024.0))
                    .append(" | entry=").append(m.entryScript);
            if (!st.luaFiles.isEmpty()) {
                sb.append(" | lua=").append(String.join(",", st.luaFiles));
            }
            sb.append('\n');
        }
        return sb.length() == 0 ? "(no mods installed)\n" : sb.toString();
    }

    private static String buildInstalledModsJson(ModStore modStore, List<ModEntry> mods) {
        JSONArray arr = new JSONArray();
        File root = modStore.getModsRoot();
        for (ModEntry m : mods) {
            try {
                File modPath = new File(root, m.storageName);
                ModFolderStats st = new ModFolderStats();
                boolean entryExists = false;
                if (m.kind == ModEntry.Kind.FOLDER_LUA && modPath.isDirectory()) {
                    collectStats(modPath, modPath, st);
                    entryExists = new File(modPath, m.entryScript).isFile();
                } else if (modPath.isFile()) {
                    st.fileCount = 1;
                    st.totalBytes = modPath.length();
                    entryExists = true;
                }
                JSONObject obj = new JSONObject();
                obj.put("id", m.id);
                obj.put("name", m.name);
                obj.put("version", m.version);
                obj.put("author", m.author);
                obj.put("enabled", m.enabled);
                obj.put("kind", m.kind == ModEntry.Kind.FOLDER_LUA ? "folder" : "json");
                obj.put("entry", m.entryScript);
                obj.put("entry_exists", entryExists);
                obj.put("has_json", m.hasJson);
                obj.put("has_bytecode_cache", st.hasBytecodeCache);
                obj.put("file_count", st.fileCount);
                obj.put("total_bytes", st.totalBytes);
                JSONArray luaArr = new JSONArray();
                for (String lf : st.luaFiles) {
                    luaArr.put(lf);
                }
                obj.put("lua_files", luaArr);
                arr.put(obj);
            } catch (Exception ignored) {
            }
        }
        try {
            return arr.toString(2);
        } catch (Exception e) {
            return arr.toString();
        }
    }

    public static String buildFullClipboardReport(
            Context ctx,
            ModStore modStore,
            TargetAppInspector.InspectionResult appInfo) {
        List<ModEntry> mods = modStore.listMods();
        String report = modStore.getLastModReport();
        StringBuilder sb = new StringBuilder();
        sb.append(buildSummaryHeader(ctx, modStore, appInfo, mods));
        sb.append("\n--- INSTALLED MODS ---\n");
        sb.append(buildInstalledModsText(modStore, mods));
        sb.append("\n--- LAST GAME MODLOADER REPORT ---\n");
        sb.append((report == null || report.trim().isEmpty()) ? "(none received yet)\n" : report.trim() + "\n");
        sb.append("\n--- MANAGER SESSION EVENTS ---\n");
        sb.append(dumpEvents());
        return sb.toString();
    }

    public static void writeDebugZip(
            Context ctx,
            ModStore modStore,
            TargetAppInspector.InspectionResult appInfo,
            OutputStream dest) throws IOException {
        List<ModEntry> mods = modStore.listMods();
        String summary = buildSummaryHeader(ctx, modStore, appInfo, mods);
        String modsText = buildInstalledModsText(modStore, mods);
        String modsJson = buildInstalledModsJson(modStore, mods);
        String report = modStore.getLastModReport();
        String reportText = (report == null || report.trim().isEmpty())
                ? "(no diagnostic report received from Geiger Offline yet)\n"
                : report.trim() + "\n";
        String eventsText = dumpEvents();

        File modIndexFile = new File(modStore.getModsRoot(), "mod_index.json");
        byte[] modIndexBytes = readBytesQuiet(modIndexFile);

        try (ZipOutputStream zos = new ZipOutputStream(dest)) {
            writeZipText(zos, "summary.txt", summary);
            writeZipText(zos, "installed_mods.txt", modsText);
            writeZipText(zos, "installed_mods.json", modsJson);
            writeZipText(zos, "modloader_report.txt", reportText);
            writeZipText(zos, "manager_events.log", eventsText);
            if (modIndexBytes != null) {
                zos.putNextEntry(new ZipEntry("mod_index.json"));
                zos.write(modIndexBytes);
                zos.closeEntry();
            }
        }
    }

    private static void writeZipText(ZipOutputStream zos, String name, String content) throws IOException {
        zos.putNextEntry(new ZipEntry(name));
        zos.write((content != null ? content : "").getBytes(StandardCharsets.UTF_8));
        zos.closeEntry();
    }

    private static byte[] readBytesQuiet(File f) {
        if (f == null || !f.isFile() || f.length() > 8L * 1024L * 1024L) {
            return null;
        }
        try (FileInputStream fis = new FileInputStream(f);
             ByteArrayOutputStream bos = new ByteArrayOutputStream()) {
            byte[] buf = new byte[8192];
            int n;
            while ((n = fis.read(buf)) > 0) {
                bos.write(buf, 0, n);
            }
            return bos.toByteArray();
        } catch (IOException e) {
            return null;
        }
    }
}
