TYPE
  GVL_TYPE : STRUCT
    MQTT_Startup_Delay : BOOL;
    TCPCL_Startup_Delay : BOOL;
    TCPSV_Startup_Delay : BOOL;
  END_STRUCT;
END_TYPE

PROGRAM ld_Basics
  VAR
    MOTOR_ON : BOOL;
    TON0 : TON;
    TON1 : TON;
    BLINK_OFF : BOOL;
    BLINK_ON : BOOL;
    BLINK_OFF_DELAY : TIME;
    BLINK_ON_DELAY : TIME;
    MESSAGE_TEXT : WSTRING;
    ALWAYS_ON : BOOL;
    TON2 : TON;
    TON3 : TON;
    TON4 : TON;
  END_VAR
  VAR
    START_PB AT %IX0.0 : BOOL;
    STOP_PB AT %IX0.1 : BOOL;
    OPC_DATA_1 AT %MW0 : INT;
    OPC_DATA_2 AT %MD0 : DINT;
    OPC_DATA_3 AT %MD2 : DINT;
  END_VAR
  VAR_EXTERNAL
    GVL : GVL_TYPE;
  END_VAR
  VAR
    _TMP_R_TRIG8170820 : R_TRIG;
    R_TRIG1 : R_TRIG;
    R_TRIG2 : R_TRIG;
    _TMP_MOVE3701373_ENO : BOOL;
    _TMP_MOVE3701373_OUT : WSTRING;
    _TMP_MOVE8232076_ENO : BOOL;
    _TMP_MOVE8232076_OUT : WSTRING;
    _TMP_INC10104032_ENO : BOOL;
    _TMP_INC10104032_OUT : INT;
    _TMP_SUB5459386_ENO : BOOL;
    _TMP_SUB5459386_OUT : DINT;
    _TMP_MUL6109242_ENO : BOOL;
    _TMP_MUL6109242_OUT : INT;
  END_VAR

  MOTOR_ON := NOT(STOP_PB) AND (MOTOR_ON OR START_PB);
  TON0(IN := NOT(BLINK_OFF), PT := BLINK_OFF_DELAY);
  TON1(IN := BLINK_ON AND NOT(BLINK_OFF), PT := BLINK_ON_DELAY);
  BLINK_OFF := TON1.Q;
  BLINK_ON := TON0.Q OR TON1.Q;
  _TMP_MOVE3701373_OUT := MOVE(EN := BLINK_ON AND NOT(ALWAYS_ON), IN := "BLINK ON", ENO => _TMP_MOVE3701373_ENO);
  IF _TMP_MOVE3701373_ENO THEN
      MESSAGE_TEXT := _TMP_MOVE3701373_OUT;
  END_IF;
  _TMP_MOVE8232076_OUT := MOVE(EN := BLINK_OFF AND NOT(ALWAYS_ON), IN := "BLINK OFF", ENO => _TMP_MOVE8232076_ENO);
  IF _TMP_MOVE8232076_ENO THEN
      MESSAGE_TEXT := _TMP_MOVE8232076_OUT;
  END_IF;
  _TMP_R_TRIG8170820(CLK := BLINK_ON);
  _TMP_INC10104032_OUT := INC(EN := _TMP_R_TRIG8170820.Q AND NOT(ALWAYS_ON), X := OPC_DATA_1, D := 1, M := 9999, ENO => _TMP_INC10104032_ENO);
  IF _TMP_INC10104032_ENO THEN
      OPC_DATA_1 := _TMP_INC10104032_OUT;
  END_IF;
  R_TRIG1(CLK := BLINK_ON);
  _TMP_SUB5459386_OUT := SUB(EN := R_TRIG1.Q AND NOT(ALWAYS_ON), IN1 := OPC_DATA_2, IN2 := 1, ENO => _TMP_SUB5459386_ENO);
  IF _TMP_SUB5459386_ENO THEN
      OPC_DATA_2 := _TMP_SUB5459386_OUT;
  END_IF;
  R_TRIG2(CLK := BLINK_ON);
  _TMP_MUL6109242_OUT := MUL(EN := R_TRIG2.Q AND NOT(ALWAYS_ON), IN1 := OPC_DATA_1, IN2 := 3, ENO => _TMP_MUL6109242_ENO);
  IF _TMP_MUL6109242_ENO THEN
      OPC_DATA_3 := _TMP_MUL6109242_OUT;
  END_IF;
  TON2(IN := NOT(ALWAYS_ON), PT := T#1s);
  GVL.MQTT_Startup_Delay := TON2.Q;
  TON3(IN := NOT(ALWAYS_ON), PT := T#3s);
  GVL.TCPCL_Startup_Delay := TON3.Q;
  TON4(IN := NOT(ALWAYS_ON), PT := T#5s);
  GVL.TCPSV_Startup_Delay := TON4.Q;
END_PROGRAM

PROGRAM opc_Client
  VAR
    OPC_CLIENT_FB0 : OPC_Client_FB;
    WRITE_NODEID : STRING;
    WRITE_VALUE : STRING;
    WRITE_TRIG : BOOL;
    CLIENT_CONN_OK : BOOL;
    READ_VALUE : STRING;
    RCVD_OK : BOOL;
    WRITE_COMPLETE : BOOL;
    ERR_OCC : BOOL;
  END_VAR
  VAR_EXTERNAL
    GVL : GVL_TYPE;
  END_VAR

  OPC_CLIENT_FB0(ENABLE := GVL.TCPSV_Startup_Delay, ENDPOINT := 'opc.tcp://127.0.0.1:54840/opcua/NoderedServer', READ_NODE := 'ns=1;s=Actual_OEE', WRITE_NODE := 'ns=1;s=Actual_OEE', WRITE_VAL := WRITE_VALUE, WRITE_TRIG := WRITE_TRIG, POLL_MS := 250);
  CLIENT_CONN_OK := OPC_CLIENT_FB0.CONNECTED;
  READ_VALUE := OPC_CLIENT_FB0.READ_VAL;
  RCVD_OK := OPC_CLIENT_FB0.DATA_RCVD;
  WRITE_COMPLETE := OPC_CLIENT_FB0.WRITE_DONE;
  ERR_OCC := OPC_CLIENT_FB0.ERROR;
END_PROGRAM

FUNCTION_BLOCK OPC_Client_FB
  VAR_INPUT
    ENABLE : BOOL;
    ENDPOINT : STRING;
    READ_NODE : STRING;
    WRITE_NODE : STRING;
    WRITE_VAL : STRING;
    WRITE_TRIG : BOOL;
    POLL_MS : INT;
  END_VAR
  VAR_OUTPUT
    CONNECTED : BOOL;
    READ_VAL : STRING;
    DATA_RCVD : BOOL;
    WRITE_DONE : BOOL;
    ERROR : BOOL;
  END_VAR
  VAR
    first_run : BOOL;
    shm_in_ptr : ULINT;
    shm_out_ptr : ULINT;
  END_VAR

  (* Type definitions *)
  {external
      #define STR_LEN_TYPE int8_t
      #define STR_MAX_LEN 126
      typedef STR_LEN_TYPE __strlen_t;
      // These MUST be packed in their own right, not merely used inside a packed
      // struct: #pragma pack applies to the struct being defined, never to a
      // member type that was already laid out. shm_iec_string_t survived without
      // it only because uint8_t needs no alignment; the wstring uint16_t body
      // forces a padding byte after the length field, making it 254 bytes where
      // Python packs 253 - a one-byte shift that corrupts every later field.
      #pragma pack(push, 1)
      typedef struct {
          __strlen_t len;
          uint8_t body[STR_MAX_LEN];
      } shm_iec_string_t;
      typedef struct {
          __strlen_t len;
          uint16_t body[STR_MAX_LEN];
      } shm_iec_wstring_t;
      #pragma pack(pop)

      #pragma pack(push, 1)
      typedef struct {
          uint8_t ENABLE;
          shm_iec_string_t ENDPOINT;
          shm_iec_string_t READ_NODE;
          shm_iec_string_t WRITE_NODE;
          shm_iec_string_t WRITE_VAL;
          uint8_t WRITE_TRIG;
          int16_t POLL_MS;
      } shm_data_in_t;
      #pragma pack(pop)

      #pragma pack(push, 1)
      typedef struct {
          uint8_t CONNECTED;
          shm_iec_string_t READ_VAL;
          uint8_t DATA_RCVD;
          uint8_t WRITE_DONE;
          uint8_t ERROR;
      } shm_data_out_t;
      #pragma pack(pop)

  }

  if first_run = false then
      {external
          pid_t pid = getpid();
          void *shm_in_ptr = NULL;
          void *shm_out_ptr = NULL;
          char shm_name[128];
          create_shm_name(shm_name, sizeof(shm_name));

          const char *script_name = "OPC_Client_FB.py";
          const char script_template[] =
              "\n"
              "from enum import IntEnum\n"
              "\n"
              "# This block uses no structures, enumerations or function block instances\n"
              "# ================================================================\n"
              "# DISCLAIMER: Python Function Block Execution\n"
              "#\n"
              "# This block runs asynchronously from the main PLC runtime.\n"
              "# ---------------------------------------------------------------\n"
              "# - All variables are shared with the runtime through shared memory.\n"
              "# - The block_init() function is called once when the block starts.\n"
              "# - The block_loop() function is called periodically (~100ms).\n"
              "# - IMPORTANT: This periodic call DOES NOT follow the PLC scan cycle.\n"
              "#   It is NOT guaranteed that block_loop() will execute once per scan.\n"
              "#\n"
              "# Use this block for non-time-critical tasks. For logic that must\n"
              "# match the PLC scan cycle, use standard IEC 61131-3 function blocks.\n"
              "# ================================================================\n"
              "\n"
              "import asyncio, os, struct, threading, time\n"
              "from multiprocessing import shared_memory\n"
              "from asyncua import Client, ua\n"
              "\n"
              "_thread = None\n"
              "_stop_event = threading.Event()\n"
              "_is_connected = False\n"
              "_has_error = False\n"
              "_latest_read = \"\"\n"
              "_new_read_flag = False\n"
              "_write_req = None\n"
              "_write_done_flag = False\n"
              "_last_write_trig = False\n"
              "\n"
              "def _cast_for_variant(raw_str, variant_type):\n"
              "    s = raw_str.strip()\n"
              "    if variant_type == ua.VariantType.Boolean:\n"
              "        return s.lower() in (\"1\", \"true\", \"on\", \"yes\")\n"
              "    if variant_type in (\n"
              "        ua.VariantType.SByte, ua.VariantType.Byte,\n"
              "        ua.VariantType.Int16, ua.VariantType.UInt16,\n"
              "        ua.VariantType.Int32, ua.VariantType.UInt32,\n"
              "        ua.VariantType.Int64, ua.VariantType.UInt64,\n"
              "    ):\n"
              "        return int(float(s))\n"
              "    if variant_type in (ua.VariantType.Float, ua.VariantType.Double):\n"
              "        return float(s)\n"
              "    return raw_str\n"
              "\n"
              "async def _opcua_async_loop(endpoint, get_cfg):\n"
              "    global _is_connected, _has_error, _latest_read, _new_read_flag, _write_req, _write_done_flag\n"
              "    while not _stop_event.is_set():\n"
              "        client = Client(url=endpoint, timeout=5.0)\n"
              "        # Prevent node-opcua (Node-RED) from overriding 127.0.0.1 with PC hostname\n"
              "        client.session_timeout = 30000\n"
              "        try:\n"
              "            await client.connect()\n"
              "            _is_connected = True\n"
              "            _has_error = False\n"
              "            print(f\"[OPCUA_CLIENT] Connected to {endpoint}\", flush=True)\n"
              "            while not _stop_event.is_set():\n"
              "                read_nid, poll_sec = get_cfg()\n"
              "\n"
              "                # 1. Handle pending write request\n"
              "                req = _write_req\n"
              "                if req is not None:\n"
              "                    _write_req = None\n"
              "                    w_nid, w_val = req\n"
              "                    try:\n"
              "                        node = client.get_node(w_nid)\n"
              "                        vtype = await node.read_data_type_as_variant_type()\n"
              "                        cast_val = _cast_for_variant(w_val, vtype)\n"
              "                        await node.write_value(ua.DataValue(ua.Variant(cast_val, vtype)))\n"
              "                        _write_done_flag = True\n"
              "                    except Exception as e:\n"
              "                        print(f\"[OPCUA_CLIENT] Write error ({w_nid}): {e}\", flush=True)\n"
              "                        _has_error = True\n"
              "\n"
              "                # 2. Poll read node\n"
              "                if read_nid:\n"
              "                    try:\n"
              "                        r_node = client.get_node(read_nid)\n"
              "                        val = await r_node.read_value()\n"
              "                        _latest_read = str(val)[:126]\n"
              "                        _new_read_flag = True\n"
              "                    except Exception as e:\n"
              "                        print(f\"[OPCUA_CLIENT] Read error ({read_nid}): {e}\", flush=True)\n"
              "                        _has_error = True\n"
              "\n"
              "                await asyncio.sleep(poll_sec)\n"
              "        except Exception as e:\n"
              "            print(f\"[OPCUA_CLIENT] Connection error ({endpoint}): {type(e).__name__}: {e}\", flush=True)\n"
              "            _has_error = True\n"
              "        finally:\n"
              "            _is_connected = False\n"
              "            try:\n"
              "                await client.disconnect()\n"
              "            except Exception:\n"
              "                pass\n"
              "\n"
              "        if not _stop_event.is_set():\n"
              "            await asyncio.sleep(1.5)\n"
              "\n"
              "def _thread_entry(endpoint, get_cfg):\n"
              "    loop = asyncio.new_event_loop()\n"
              "    asyncio.set_event_loop(loop)\n"
              "    try:\n"
              "        loop.run_until_complete(_opcua_async_loop(endpoint, get_cfg))\n"
              "    finally:\n"
              "        loop.close()\n"
              "\n"
              "def block_init():\n"
              "    global _thread, _is_connected, _has_error, _latest_read, _new_read_flag, _write_req, _write_done_flag, _last_write_trig\n"
              "    global CONNECTED, READ_VAL, DATA_RCVD, WRITE_DONE, ERROR\n"
              "    _stop_event.clear()\n"
              "    _thread = None\n"
              "    _is_connected = False\n"
              "    _has_error = False\n"
              "    _latest_read = \"\"\n"
              "    _new_read_flag = False\n"
              "    _write_req = None\n"
              "    _write_done_flag = False\n"
              "    _last_write_trig = False\n"
              "    CONNECTED = False\n"
              "    READ_VAL = \"\"\n"
              "    DATA_RCVD = False\n"
              "    WRITE_DONE = False\n"
              "    ERROR = False\n"
              "\n"
              "def block_loop():\n"
              "    global _thread, _is_connected, _has_error, _latest_read, _new_read_flag, _write_req, _write_done_flag, _last_write_trig\n"
              "    global CONNECTED, READ_VAL, DATA_RCVD, WRITE_DONE, ERROR\n"
              "\n"
              "    g = globals()\n"
              "    if not bool(g.get(\"ENABLE\", False)):\n"
              "        if _thread is not None:\n"
              "            _stop_event.set()\n"
              "            _thread = None\n"
              "        _is_connected = False\n"
              "        _has_error = False\n"
              "        _last_write_trig = False\n"
              "        CONNECTED = False\n"
              "        READ_VAL = _latest_read\n"
              "        DATA_RCVD = False\n"
              "        WRITE_DONE = False\n"
              "        ERROR = False\n"
              "        return\n"
              "\n"
              "    if _thread is None:\n"
              "        ep = str(g.get(\"ENDPOINT\", \"\")).strip() or \"opc.tcp://127.0.0.1:4840\"\n"
              "        _stop_event.clear()\n"
              "        def _get_cfg():\n"
              "            rn = str(globals().get(\"READ_NODE\", \"\")).strip()\n"
              "            pm = int(globals().get(\"POLL_MS\", 250) or 250)\n"
              "            return rn, max(0.05, pm / 1000.0)\n"
              "        _thread = threading.Thread(target=_thread_entry, args=(ep, _get_cfg), daemon=True)\n"
              "        _thread.start()\n"
              "\n"
              "\n"
              "    w_trig = bool(g.get(\"WRITE_TRIG\", False))\n"
              "    if w_trig and not _last_write_trig and _is_connected:\n"
              "        wn = str(g.get(\"WRITE_NODE\", \"\")).strip()\n"
              "        wv = str(g.get(\"WRITE_VAL\", \"\"))\n"
              "        if wn:\n"
              "            _write_req = (wn, wv)\n"
              "    _last_write_trig = w_trig\n"
              "\n"
              "    CONNECTED = bool(_is_connected)\n"
              "    ERROR = bool(_has_error)\n"
              "    READ_VAL = str(_latest_read)\n"
              "    DATA_RCVD = _new_read_flag\n"
              "    _new_read_flag = False\n"
              "    WRITE_DONE = _write_done_flag\n"
              "    _write_done_flag = False\n"
              "\n"
              "\n"
              "\n"
              "plc_pid = %d\n"
              "\n"
              "# (path, objectPath, kind, offset, size, enumClass) — one row per scalar,\n"
              "# in the order the packed struct declares its fields.\n"
              "_SHM_IN = (\n"
              "    (('ENABLE',), (None,), 'B', 0, 1, None),\n"
              "    (('ENDPOINT',), (None,), 'str', 1, 127, None),\n"
              "    (('READ_NODE',), (None,), 'str', 128, 127, None),\n"
              "    (('WRITE_NODE',), (None,), 'str', 255, 127, None),\n"
              "    (('WRITE_VAL',), (None,), 'str', 382, 127, None),\n"
              "    (('WRITE_TRIG',), (None,), 'B', 509, 1, None),\n"
              "    (('POLL_MS',), (None,), 'h', 510, 2, None),\n"
              ")\n"
              "\n"
              "# (path, objectPath, kind, offset, size, enumClass) — one row per scalar,\n"
              "# in the order the packed struct declares its fields.\n"
              "_SHM_OUT = (\n"
              "    (('CONNECTED',), (None,), 'B', 0, 1, None),\n"
              "    (('READ_VAL',), (None,), 'str', 1, 127, None),\n"
              "    (('DATA_RCVD',), (None,), 'B', 128, 1, None),\n"
              "    (('WRITE_DONE',), (None,), 'B', 129, 1, None),\n"
              "    (('ERROR',), (None,), 'B', 130, 1, None),\n"
              ")\n"
              "\n"
              "# ===================================================================\n"
              "# OpenPLC shared-memory runtime — fixed, identical in every build.\n"
              "# The layout tables above are the only project-specific part; this\n"
              "# code reads them. Do not edit: it is emitted verbatim by the editor.\n"
              "# ===================================================================\n"
              "_STR_CHARS = 126\n"
              "\n"
              "\n"
              "def _shm_total(layout):\n"
              "    \"\"\"Packed width the layout describes, for the startup size check.\"\"\"\n"
              "    return max((off + size for _p, _o, _k, off, size, _e in layout), default=0)\n"
              "\n"
              "\n"
              "def _shm_get(buf, kind, off):\n"
              "    \"\"\"One field out of the segment.\"\"\"\n"
              "    if kind == 'str':\n"
              "        n = buf[off]\n"
              "        n = max(0, min(n, _STR_CHARS))\n"
              "        return bytes(buf[off + 1:off + 1 + n]).decode('utf-8', errors='ignore')\n"
              "    if kind == 'wstr':\n"
              "        # The prefix counts UTF-16 code units, so the byte slice is twice it.\n"
              "        n = buf[off]\n"
              "        n = max(0, min(n, _STR_CHARS))\n"
              "        return bytes(buf[off + 1:off + 1 + n * 2]).decode('utf-16-le', errors='ignore')\n"
              "    return struct.unpack_from('=' + kind, buf, off)[0]\n"
              "\n"
              "\n"
              "def _shm_put(buf, kind, off, value):\n"
              "    \"\"\"One field into the segment.\"\"\"\n"
              "    if kind == 'str':\n"
              "        body = str(value).encode('utf-8')[:_STR_CHARS]\n"
              "        buf[off] = len(body)\n"
              "        buf[off + 1:off + 1 + _STR_CHARS] = body.ljust(_STR_CHARS, b'\\0')\n"
              "        return\n"
              "    if kind == 'wstr':\n"
              "        # Truncate on a code-unit boundary, never mid-unit. Integer division\n"
              "        # rather than the modulo operator, deliberately: see the note above.\n"
              "        body = str(value).encode('utf-16-le')[:_STR_CHARS * 2]\n"
              "        body = body[:(len(body) // 2) * 2]\n"
              "        buf[off] = len(body) // 2\n"
              "        buf[off + 1:off + 1 + _STR_CHARS * 2] = body.ljust(_STR_CHARS * 2, b'\\0')\n"
              "        return\n"
              "    struct.pack_into('=' + kind, buf, off, value)\n"
              "\n"
              "\n"
              "def _node_get(holder, key):\n"
              "    if isinstance(holder, dict):\n"
              "        return holder.get(key)\n"
              "    if isinstance(key, int):\n"
              "        return holder[key] if key < len(holder) else None\n"
              "    return getattr(holder, key, None)\n"
              "\n"
              "\n"
              "def _node_put(holder, key, value):\n"
              "    if isinstance(holder, dict):\n"
              "        holder[key] = value\n"
              "    elif isinstance(key, int):\n"
              "        # Lists grow to fit, so no length table is needed: the indices in the\n"
              "        # layout are exactly the elements that exist.\n"
              "        while len(holder) <= key:\n"
              "            holder.append(None)\n"
              "        holder[key] = value\n"
              "    else:\n"
              "        setattr(holder, key, value)\n"
              "\n"
              "\n"
              "def _shm_unpack(buf, layout, scope):\n"
              "    \"\"\"Read every field and rebuild the containers into 'scope'.\"\"\"\n"
              "    for path, objpath, kind, off, _size, enum in layout:\n"
              "        value = _shm_get(buf, kind, off)\n"
              "        if enum is not None and enum in scope:\n"
              "            value = scope[enum](value)\n"
              "        holder = scope\n"
              "        for i in range(len(path) - 1):\n"
              "            child = _node_get(holder, path[i])\n"
              "            if child is None:\n"
              "                if isinstance(path[i + 1], int):\n"
              "                    child = []\n"
              "                else:\n"
              "                    cls = objpath[i]\n"
              "                    child = scope[cls]() if cls in scope else None\n"
              "                _node_put(holder, path[i], child)\n"
              "            holder = child\n"
              "        _node_put(holder, path[-1], value)\n"
              "\n"
              "\n"
              "def _shm_pack(buf, layout, scope):\n"
              "    \"\"\"Write every field back out of 'scope'.\"\"\"\n"
              "    for path, _objpath, kind, off, _size, enum in layout:\n"
              "        value = scope.get(path[0]) if isinstance(scope, dict) else None\n"
              "        for key in path[1:]:\n"
              "            value = _node_get(value, key)\n"
              "        if enum is not None:\n"
              "            value = int(value)\n"
              "        _shm_put(buf, kind, off, value)\n"
              "\n"
              "\n"
              "try:\n"
              "    shm_in = shared_memory.SharedMemory(name='%s_in')\n"
              "    shm_out = shared_memory.SharedMemory(name='%s_out')\n"
              "except Exception as e:\n"
              "    print(f'Error on shared memory: {e}')\n"
              "    exit(1)\n"
              "\n"
              "data_size_in = _shm_total(_SHM_IN)\n"
              "data_size_out = _shm_total(_SHM_OUT)\n"
              "\n"
              "# The segment was created with sizeof() of the packed struct the C side\n"
              "# compiled. If the table and that struct disagree, every field after the first\n"
              "# difference is misread — so refuse to start rather than run on a layout that\n"
              "# does not describe the memory. Costs one comparison, once.\n"
              "if data_size_in > shm_in.size or data_size_out > shm_out.size:\n"
              "    print(\n"
              "        'Layout mismatch: table needs '\n"
              "        + str(data_size_in) + '/' + str(data_size_out)\n"
              "        + ' bytes, segment provides ' + str(shm_in.size) + '/' + str(shm_out.size)\n"
              "    )\n"
              "    exit(1)\n"
              "\n"
              "# Outputs start from what the PLC already holds, not from their declarations.\n"
              "# The stub publishes the live values into shared memory when it maps the\n"
              "# segment, so a block that never assigns an output leaves it untouched — and a\n"
              "# RETAIN output survives the restart it exists to survive.\n"
              "_shm_unpack(shm_out.buf, _SHM_OUT, globals())\n"
              "\n"
              "# Initialize block\n"
              "block_init()\n"
              "while True:\n"
              "    try:\n"
              "        os.kill(plc_pid, 0)\n"
              "    except Exception as e:\n"
              "        print('PLC runtime has stopped.')\n"
              "        break\n"
              "\n"
              "    _shm_unpack(shm_in.buf, _SHM_IN, globals())\n"
              "\n"
              "    # Run block\n"
              "    block_loop()\n"
              "\n"
              "    _shm_pack(shm_out.buf, _SHM_OUT, globals())\n"
              "\n"
              "    # Sleep for 100ms\n"
              "    time.sleep(0.1)\n"
              "print('Stopping Python block: OPC_Client_FB')\n"
              "try:\n"
              "    shm_in.close()\n"
              "    shm_in.unlink()\n"
              "    shm_out.close()\n"
              "    shm_out.unlink()\n"
              "except Exception as e:\n"
              "    print(f'Cleanup error: {e}')\n"
              "";

          if (python_block_loader(script_name, script_template, shm_name, sizeof(shm_data_in_t), sizeof(shm_data_out_t), &shm_in_ptr, &shm_out_ptr, pid) < 0)
          {
              printf("an error occurred!\n");
              return;
          }

          SHM_IN_PTR = (uint64_t)shm_in_ptr;
          SHM_OUT_PTR = (uint64_t)shm_out_ptr;

          // Publish the current IEC output values so the Python side can seed
          // from them instead of from its declarations. Shared memory is created
          // zeroed; without this the block's first write-back would overwrite the
          // IEC value (a retained one included) with a default.
          shm_data_out_t seed_out;
          std::memset(&seed_out, 0, sizeof(seed_out));
          seed_out.CONNECTED = CONNECTED;
          { auto __s = READ_VAL.get();
            __strlen_t __n = (__strlen_t)(__s.length() < STR_MAX_LEN ? __s.length() : STR_MAX_LEN);
            seed_out.READ_VAL.len = __n;
            std::memset(seed_out.READ_VAL.body, 0, STR_MAX_LEN);
            std::memcpy(seed_out.READ_VAL.body, __s.c_str(), (size_t)__n); }
          seed_out.DATA_RCVD = DATA_RCVD;
          seed_out.WRITE_DONE = WRITE_DONE;
          seed_out.ERROR = ERROR;
          memcpy(shm_out_ptr, &seed_out, sizeof(seed_out));
      }
      first_run := true;
  else
      {external
          void *shm_in_ptr = (void *)(uint64_t)SHM_IN_PTR;
          if (shm_in_ptr == NULL)
          {
              printf("shm_in_ptr is NULL!\n");
              return;
          }
          void *shm_out_ptr = (void *)(uint64_t)SHM_OUT_PTR;
          if (shm_out_ptr == NULL)
          {
              printf("shm_out_ptr is NULL!\n");
              return;
          }

          shm_data_in_t data_in;
          data_in.ENABLE = ENABLE;
          { auto __s = ENDPOINT.get();
            __strlen_t __n = (__strlen_t)(__s.length() < STR_MAX_LEN ? __s.length() : STR_MAX_LEN);
            data_in.ENDPOINT.len = __n;
            std::memset(data_in.ENDPOINT.body, 0, STR_MAX_LEN);
            std::memcpy(data_in.ENDPOINT.body, __s.c_str(), (size_t)__n); }
          { auto __s = READ_NODE.get();
            __strlen_t __n = (__strlen_t)(__s.length() < STR_MAX_LEN ? __s.length() : STR_MAX_LEN);
            data_in.READ_NODE.len = __n;
            std::memset(data_in.READ_NODE.body, 0, STR_MAX_LEN);
            std::memcpy(data_in.READ_NODE.body, __s.c_str(), (size_t)__n); }
          { auto __s = WRITE_NODE.get();
            __strlen_t __n = (__strlen_t)(__s.length() < STR_MAX_LEN ? __s.length() : STR_MAX_LEN);
            data_in.WRITE_NODE.len = __n;
            std::memset(data_in.WRITE_NODE.body, 0, STR_MAX_LEN);
            std::memcpy(data_in.WRITE_NODE.body, __s.c_str(), (size_t)__n); }
          { auto __s = WRITE_VAL.get();
            __strlen_t __n = (__strlen_t)(__s.length() < STR_MAX_LEN ? __s.length() : STR_MAX_LEN);
            data_in.WRITE_VAL.len = __n;
            std::memset(data_in.WRITE_VAL.body, 0, STR_MAX_LEN);
            std::memcpy(data_in.WRITE_VAL.body, __s.c_str(), (size_t)__n); }
          data_in.WRITE_TRIG = WRITE_TRIG;
          data_in.POLL_MS = POLL_MS;
          memcpy(shm_in_ptr, &data_in, sizeof(data_in));

          shm_data_out_t data_out;
          memcpy(&data_out, shm_out_ptr, sizeof(data_out));
          CONNECTED = data_out.CONNECTED;
          { auto __cur = READ_VAL.get();
            if (__cur.length() <= STR_MAX_LEN)
              READ_VAL = strucpp::IEC_STRING::value_type(reinterpret_cast<const char*>(data_out.READ_VAL.body), data_out.READ_VAL.len); }
          DATA_RCVD = data_out.DATA_RCVD;
          WRITE_DONE = data_out.WRITE_DONE;
          ERROR = data_out.ERROR;
      }
  end_if;
END_FUNCTION_BLOCK


CONFIGURATION Config0
  VAR_GLOBAL
    GVL : GVL_TYPE;
  END_VAR

  RESOURCE Res0 ON PLC
    TASK task0(INTERVAL := T#50ms,PRIORITY := 3);
    PROGRAM instance0 WITH task0 : ld_Basics;
    PROGRAM instance1 WITH task0 : opc_Client;
  END_RESOURCE
END_CONFIGURATION
