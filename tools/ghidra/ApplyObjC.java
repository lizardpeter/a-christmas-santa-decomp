// Apply what the executable's own symbol and Objective-C records say, before the export and the decompiler:
//   - create every function in macho/functions.tsv Ghidra did not find
//   - build one structure per class from macho/ivars.tsv (inherited variables included)
//   - give every method its real prototype (self typed as its class, struct arguments split into their words)
//   - mark instance-variable offsets and non-lazy pointers constant, so accesses decompile as self->name
// Args: <analysis/<build>/macho folder>
//@category Santa
import java.io.File;
import java.nio.file.Files;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.HashSet;
import java.util.Map;
import java.util.Set;

import ghidra.app.script.GhidraScript;
import ghidra.program.model.address.Address;
import ghidra.program.model.data.*;
import ghidra.program.model.listing.*;
import ghidra.program.model.listing.Function.FunctionUpdateType;
import ghidra.program.model.mem.MemoryBlock;
import ghidra.program.model.symbol.SourceType;
import ghidra.program.model.symbol.Symbol;
import ghidra.program.model.symbol.SymbolIterator;

public class ApplyObjC extends GhidraScript {
	static final CategoryPath CAT = new CategoryPath("/objc");
	DataTypeManager dtm;
	Map<String, Structure> structs = new HashMap<>();
	String enc;
	int pos;

	List<String[]> tsv(File dir, String name) throws Exception {
		List<String[]> rows = new ArrayList<>();
		for (String line : Files.readAllLines(new File(dir, name).toPath())) {
			rows.add(line.split("\t", -1));
		}
		rows.remove(0);
		return rows;
	}

	DataType pointer(DataType t) {
		return new PointerDataType(t, 4, dtm);
	}

	// Parse one type encoding at pos. Structures become one type per 4-byte-or-larger member in `flat`.
	DataType type(List<DataType> flat) {
		while (pos < enc.length() && "rnNoORV".indexOf(enc.charAt(pos)) >= 0) {
			pos++;
		}
		if (pos >= enc.length()) {
			return null;
		}
		char c = enc.charAt(pos++);
		DataType t;
		switch (c) {
			case 'v': t = VoidDataType.dataType; break;
			case 'c': t = CharDataType.dataType; break;
			case 'C': t = UnsignedCharDataType.dataType; break;
			case 'B': t = BooleanDataType.dataType; break;
			case 's': t = ShortDataType.dataType; break;
			case 'S': t = UnsignedShortDataType.dataType; break;
			case 'i': case 'l': t = IntegerDataType.dataType; break;
			case 'I': case 'L': t = UnsignedIntegerDataType.dataType; break;
			case 'q': t = LongLongDataType.dataType; break;
			case 'Q': t = UnsignedLongLongDataType.dataType; break;
			case 'f': t = FloatDataType.dataType; break;
			case 'd': t = DoubleDataType.dataType; break;
			case '*': case ':': t = pointer(CharDataType.dataType); break;
			case '^': {
				type(new ArrayList<>());
				t = pointer(VoidDataType.dataType);
				break;
			}
			case '@': {
				t = pointer(VoidDataType.dataType);
				if (pos < enc.length() && enc.charAt(pos) == '"') {
					int e = enc.indexOf('"', pos + 1);
					Structure s = structs.get(enc.substring(pos + 1, e));
					if (s != null) {
						t = pointer(s);
					}
					pos = e + 1;
				}
				break;
			}
			case '{': case '(': {
				int depth = 1, start = pos;
				int eq = enc.indexOf('=', pos);
				int i = pos;
				for (; depth > 0; i++) {
					char x = enc.charAt(i);
					depth += (x == '{' || x == '(') ? 1 : (x == '}' || x == ')') ? -1 : 0;
				}
				int end = i - 1;
				if (c == '{' && eq > 0 && eq < end) {
					String name = enc.substring(start, eq);
					StructureDataType s = new StructureDataType(CAT, name.equals("?") ? "anon" : name, 0, dtm);
					pos = eq + 1;
					while (pos < end) {
						String field = null;
						if (enc.charAt(pos) == '"') {
							int q = enc.indexOf('"', pos + 1);
							field = enc.substring(pos + 1, q);
							pos = q + 1;
						}
						DataType m = type(flat);
						if (m == null || m.getLength() <= 0) {
							break;
						}
						s.add(m, field, null);
					}
					pos = end + 1;
					return s.getNumComponents() == 0 ? null : s;
				}
				pos = end + 1;
				return null;
			}
			case '[': {
				int n = 0;
				while (Character.isDigit(enc.charAt(pos))) {
					n = n * 10 + enc.charAt(pos++) - '0';
				}
				DataType e = type(new ArrayList<>());
				pos = enc.indexOf(']', pos) + 1;
				return e == null || n == 0 || e.getLength() <= 0 ? null : new ArrayDataType(e, n, e.getLength());
			}
			case 'b': {
				while (pos < enc.length() && Character.isDigit(enc.charAt(pos))) {
					pos++;
				}
				return null;
			}
			default: t = pointer(VoidDataType.dataType);
		}
		flat.add(t);
		return t;
	}

	@Override
	public void run() throws Exception {
		File dir = new File(getScriptArgs()[0]);
		dtm = currentProgram.getDataTypeManager();
		int created = 0, typed = 0, failed = 0;
		for (String[] r : tsv(dir, "functions.tsv")) {
			Address a = toAddr(Long.parseLong(r[0], 16));
			if (getFunctionAt(a) == null) {
				if (getInstructionAt(a) == null) {
					disassemble(a);
				}
				if (createFunction(a, r[2].replace(' ', '_')) != null) {
					created++;
				}
			}
		}

		Map<String, String[]> classes = new HashMap<>();
		for (String[] r : tsv(dir, "classes.tsv")) {
			classes.put(r[0], r);
			Structure s = new StructureDataType(CAT, r[0], Math.max(4, Integer.parseInt(r[2])), dtm);
			structs.put(r[0], (Structure) dtm.addDataType(s, DataTypeConflictHandler.REPLACE_HANDLER));
		}
		Map<String, List<String[]>> ivars = new HashMap<>();
		for (String[] r : tsv(dir, "ivars.tsv")) {
			ivars.computeIfAbsent(r[0], k -> new ArrayList<>()).add(r);
		}
		for (String cls : classes.keySet()) {
			Structure s = structs.get(cls);
			for (String k = cls; classes.containsKey(k); k = classes.get(k)[1]) {
				for (String[] v : ivars.getOrDefault(k, List.of())) {
					enc = v[4];
					pos = 0;
					int off = Integer.parseInt(v[1]), size = Integer.parseInt(v[2]);
					DataType t = type(new ArrayList<>());
					if (size <= 0 || off + size > s.getLength()) {
						continue;
					}
					if (t == null || t.getLength() != size) {
						t = new ArrayDataType(Undefined1DataType.dataType, size, 1);
					}
					s.replaceAtOffset(off, t, size, v[3], null);
				}
			}
			s.replaceAtOffset(0, pointer(VoidDataType.dataType), 4, "isa", null);
		}

		for (String[] m : tsv(dir, "methods.tsv")) {
			Function f = getFunctionAt(toAddr(Long.parseLong(m[0], 16)));
			if (f == null) {
				continue;
			}
			try {
				enc = m[4];
				pos = 0;
				List<DataType> flat = new ArrayList<>();
				boolean sret = enc.startsWith("{");
				DataType ret = type(flat);
				List<Parameter> ps = new ArrayList<>();
				if (sret) {
					ps.add(new ParameterImpl("ret", ret == null ? pointer(VoidDataType.dataType) : pointer(ret),
							currentProgram));
					ret = VoidDataType.dataType;
				}
				int n = 0;
				while (true) {
					while (pos < enc.length() && (Character.isDigit(enc.charAt(pos)) || enc.charAt(pos) == '-')) {
						pos++;
					}
					if (pos >= enc.length()) {
						break;
					}
					flat = new ArrayList<>();
					type(flat);
					if (n == 0) {
						Structure s = structs.get(m[1]);
						ps.add(new ParameterImpl("self",
								s != null && m[2].equals("-") ? pointer(s) : pointer(VoidDataType.dataType), currentProgram));
					}
					else if (n == 1) {
						ps.add(new ParameterImpl("_cmd", pointer(CharDataType.dataType), currentProgram));
					}
					else {
						for (int i = 0; i < flat.size(); i++) {
							ps.add(new ParameterImpl("a" + (n - 1) + (flat.size() > 1 ? "_" + i : ""), flat.get(i),
									currentProgram));
						}
					}
					n++;
				}
				// not the default for a function in a class namespace, which would add a C++ `this`
				f.updateFunction("__stdcall", new ReturnParameterImpl(ret == null ? VoidDataType.dataType : ret, currentProgram),
						ps, FunctionUpdateType.DYNAMIC_STORAGE_ALL_PARAMS, true, SourceType.IMPORTED);
				typed++;
			}
			catch (Exception e) {
				failed++;
				println("prototype failed: " + m[0] + " " + m[1] + " " + m[3] + " " + m[4] + ": " + e);
			}
		}

		// offsets are fixed at link time for classes in this executable; non-lazy pointers never change after load
		int constants = 0;
		SymbolIterator it = currentProgram.getSymbolTable().getSymbolIterator("*OBJC_IVAR_$_*", true);
		Set<Integer> offsets = new HashSet<>();
		while (it.hasNext()) {
			Symbol s = it.next();
			if (s.getAddress().isMemoryAddress()) {
				offsets.add((int) s.getAddress().getOffset());
				constants += constant(s.getAddress(), IntegerDataType.dataType) ? 1 : 0;
			}
		}
		for (MemoryBlock b : currentProgram.getMemory().getBlocks()) {
			// this compiler puts non-lazy pointers to symbols of its own object file in __data
			boolean nl = b.getName().equals("__nl_symbol_ptr");
			if (nl || b.getName().equals("__data")) {
				for (Address a = b.getStart(); a.add(3).compareTo(b.getEnd()) <= 0; a = a.add(4)) {
					if (nl || offsets.contains(currentProgram.getMemory().getInt(a))) {
						constants += constant(a, PointerDataType.dataType) ? 1 : 0;
					}
				}
			}
		}
		println(String.format("ApplyObjC: %d functions created, %d classes, %d prototypes (%d failed), %d constants",
				created, structs.size(), typed, failed, constants));
	}

	boolean constant(Address a, DataType t) throws Exception {
		if (currentProgram.getMemory().getInt(a) == 0 && t instanceof Pointer) {
			return false;  // bound at load time
		}
		clearListing(a, a.add(3));
		Data d = createData(a, t);
		MutabilitySettingsDefinition.DEF.setChoice(d, MutabilitySettingsDefinition.CONSTANT);
		return true;
	}
}
