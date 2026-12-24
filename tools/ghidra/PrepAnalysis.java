// Pre-analysis script: abort when the JVM heap is too small (an out-of-memory Ghidra can hang instead of failing).
//@category Santa
import ghidra.app.util.headless.HeadlessScript;

public class PrepAnalysis extends HeadlessScript {
	@Override
	public void run() throws Exception {
		Runtime rt = Runtime.getRuntime();
		println(String.format("JVM max heap: %d MB, processors: %d", rt.maxMemory() >> 20, rt.availableProcessors()));
		if (rt.maxMemory() < (3L << 30)) {
			printerr("JVM heap below 3 GB: MAXMEM was not applied to analyzeHeadless; aborting");
			setHeadlessContinuationOption(HeadlessContinuationOption.ABORT_AND_DELETE);
			return;
		}
	}
}
