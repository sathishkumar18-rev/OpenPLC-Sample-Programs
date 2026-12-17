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

# ================================================================
# DISCLAIMER: Python Function Block Execution
#
# This block runs asynchronously from the main PLC runtime.
# ---------------------------------------------------------------
# - All variables are shared with the runtime through shared memory.
# - The block_init() function is called once when the block starts.
# - The block_loop() function is called periodically (~100ms).
# - IMPORTANT: This periodic call DOES NOT follow the PLC scan cycle.
#   It is NOT guaranteed that block_loop() will execute once per scan.
#
# Use this block for non-time-critical tasks. For logic that must
# match the PLC scan cycle, use standard IEC 61131-3 function blocks.
# ================================================================

import asyncio, os, struct, threading, time
from multiprocessing import shared_memory
from asyncua import Client, ua

_thread = None
_stop_event = threading.Event()
_is_connected = False
_has_error = False
_latest_read = ""
_new_read_flag = False
_write_req = None
_write_done_flag = False
_last_write_trig = False

def _cast_for_variant(raw_str, variant_type):
    s = raw_str.strip()
    if variant_type == ua.VariantType.Boolean:
        return s.lower() in ("1", "true", "on", "yes")
    if variant_type in (
        ua.VariantType.SByte, ua.VariantType.Byte,
        ua.VariantType.Int16, ua.VariantType.UInt16,
        ua.VariantType.Int32, ua.VariantType.UInt32,
        ua.VariantType.Int64, ua.VariantType.UInt64,
    ):
        return int(float(s))
    if variant_type in (ua.VariantType.Float, ua.VariantType.Double):
        return float(s)
    return raw_str

async def _opcua_async_loop(endpoint, get_cfg):
    global _is_connected, _has_error, _latest_read, _new_read_flag, _write_req, _write_done_flag
    while not _stop_event.is_set():
        client = Client(url=endpoint, timeout=5.0)
        # Prevent node-opcua (Node-RED) from overriding 127.0.0.1 with PC hostname
        client.session_timeout = 30000
        try:
            await client.connect()
            _is_connected = True
            _has_error = False
            print(f"[OPCUA_CLIENT] Connected to {endpoint}", flush=True)
            while not _stop_event.is_set():
                read_nid, poll_sec = get_cfg()

                # 1. Handle pending write request
                req = _write_req
                if req is not None:
                    _write_req = None
                    w_nid, w_val = req
                    try:
                        node = client.get_node(w_nid)
                        vtype = await node.read_data_type_as_variant_type()
                        cast_val = _cast_for_variant(w_val, vtype)
                        await node.write_value(ua.DataValue(ua.Variant(cast_val, vtype)))
                        _write_done_flag = True
                    except Exception as e:
                        print(f"[OPCUA_CLIENT] Write error ({w_nid}): {e}", flush=True)
                        _has_error = True

                # 2. Poll read node
                if read_nid:
                    try:
                        r_node = client.get_node(read_nid)
                        val = await r_node.read_value()
                        _latest_read = str(val)[:126]
                        _new_read_flag = True
                    except Exception as e:
                        print(f"[OPCUA_CLIENT] Read error ({read_nid}): {e}", flush=True)
                        _has_error = True

                await asyncio.sleep(poll_sec)
        except Exception as e:
            print(f"[OPCUA_CLIENT] Connection error ({endpoint}): {type(e).__name__}: {e}", flush=True)
            _has_error = True
        finally:
            _is_connected = False
            try:
                await client.disconnect()
            except Exception:
                pass

        if not _stop_event.is_set():
            await asyncio.sleep(1.5)

def _thread_entry(endpoint, get_cfg):
    loop = asyncio.new_event_loop()
    asyncio.set_event_loop(loop)
    try:
        loop.run_until_complete(_opcua_async_loop(endpoint, get_cfg))
    finally:
        loop.close()

def block_init():
    global _thread, _is_connected, _has_error, _latest_read, _new_read_flag, _write_req, _write_done_flag, _last_write_trig
    global CONNECTED, READ_VAL, DATA_RCVD, WRITE_DONE, ERROR
    _stop_event.clear()
    _thread = None
    _is_connected = False
    _has_error = False
    _latest_read = ""
    _new_read_flag = False
    _write_req = None
    _write_done_flag = False
    _last_write_trig = False
    CONNECTED = False
    READ_VAL = ""
    DATA_RCVD = False
    WRITE_DONE = False
    ERROR = False

def block_loop():
    global _thread, _is_connected, _has_error, _latest_read, _new_read_flag, _write_req, _write_done_flag, _last_write_trig
    global CONNECTED, READ_VAL, DATA_RCVD, WRITE_DONE, ERROR

    g = globals()
    if not bool(g.get("ENABLE", False)):
        if _thread is not None:
            _stop_event.set()
            _thread = None
        _is_connected = False
        _has_error = False
        _last_write_trig = False
        CONNECTED = False
        READ_VAL = _latest_read
        DATA_RCVD = False
        WRITE_DONE = False
        ERROR = False
        return

    if _thread is None:
        ep = str(g.get("ENDPOINT", "")).strip() or "opc.tcp://127.0.0.1:4840"
        _stop_event.clear()
        def _get_cfg():
            rn = str(globals().get("READ_NODE", "")).strip()
            pm = int(globals().get("POLL_MS", 250) or 250)
            return rn, max(0.05, pm / 1000.0)
        _thread = threading.Thread(target=_thread_entry, args=(ep, _get_cfg), daemon=True)
        _thread.start()


    w_trig = bool(g.get("WRITE_TRIG", False))
    if w_trig and not _last_write_trig and _is_connected:
        wn = str(g.get("WRITE_NODE", "")).strip()
        wv = str(g.get("WRITE_VAL", ""))
        if wn:
            _write_req = (wn, wv)
    _last_write_trig = w_trig

    CONNECTED = bool(_is_connected)
    ERROR = bool(_has_error)
    READ_VAL = str(_latest_read)
    DATA_RCVD = _new_read_flag
    _new_read_flag = False
    WRITE_DONE = _write_done_flag
    _write_done_flag = False



END_FUNCTION_BLOCK