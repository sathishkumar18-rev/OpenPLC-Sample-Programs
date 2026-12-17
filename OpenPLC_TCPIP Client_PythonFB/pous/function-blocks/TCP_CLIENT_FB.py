FUNCTION_BLOCK TCP_CLIENT_FB
  VAR_INPUT
    ENABLE : BOOL;
    HOST : STRING;
    PORT : INT;
    SEND_DATA : STRING;
    SEND_TRIG : BOOL;
  END_VAR
  VAR_OUTPUT
    CONNECTED : BOOL;
    RECV_DATA : STRING;
    DATA_RCVD : BOOL;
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

# ================================================================
# TCP IP - CLIENT SEND AND RECEIVE                              ==
# ================================================================

import os
import socket
import struct
import threading
import time
from multiprocessing import shared_memory

_sock = None
_thread = None
_stop_event = threading.Event()
_is_connected = False
_has_error = False
_last_send_trig = False
_latest_recv = ""
_new_data_flag = False

def _client_worker(host, port):
    global _sock, _is_connected, _has_error, _latest_recv, _new_data_flag
    while not _stop_event.is_set():
        s = None
        try:
            s = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
            s.settimeout(3.0)
            s.connect((host, port))
            s.settimeout(0.5)
            _sock = s
            _is_connected = True
            _has_error = False

            while not _stop_event.is_set():
                try:
                    data = s.recv(1024)
                    if not data:
                        break
                    _latest_recv = data.decode("utf-8", errors="replace")[:126]
                    _new_data_flag = True
                except socket.timeout:
                    continue
        except Exception:
            _has_error = True
        finally:
            _is_connected = False
            _sock = None
            if s is not None:
                try:
                    s.close()
                except Exception:
                    pass
        if not _stop_event.is_set():
            time.sleep(1.0)

def block_init():
    global _sock, _thread, _is_connected, _has_error, _last_send_trig, _latest_recv, _new_data_flag
    global CONNECTED, RECV_DATA, DATA_RCVD, ERROR
    _stop_event.clear()
    _sock = None
    _thread = None
    _is_connected = False
    _has_error = False
    _last_send_trig = False
    _latest_recv = ""
    _new_data_flag = False
    CONNECTED = False
    RECV_DATA = ""
    DATA_RCVD = False
    ERROR = False

def block_loop():
    global _sock, _thread, _is_connected, _has_error, _last_send_trig, _latest_recv, _new_data_flag
    global CONNECTED, RECV_DATA, DATA_RCVD, ERROR

    if not bool(globals().get("ENABLE", False)):
        if _thread is not None:
            _stop_event.set()
            if _sock is not None:
                try:
                    _sock.close()
                except Exception:
                    pass
            _thread = None
        _is_connected = False
        _has_error = False
        _last_send_trig = False
        CONNECTED = False
        RECV_DATA = _latest_recv
        DATA_RCVD = False
        ERROR = False
        return

    if _thread is None:
        _stop_event.clear()
        raw_host = globals().get("HOST", "127.0.0.1")
        raw_port = globals().get("PORT", 5000)
        target_host = str(raw_host).strip() if raw_host else "127.0.0.1"
        target_port = int(raw_port) if (raw_port is not None and int(raw_port) > 0) else 5000
        _thread = threading.Thread(target=_client_worker, args=(target_host, target_port), daemon=True)
        _thread.start()

    trig_now = bool(globals().get("SEND_TRIG", False))
    if trig_now and not _last_send_trig and _is_connected and _sock is not None:
        try:
            raw_send = globals().get("SEND_DATA", "")
            payload = str(raw_send).encode("utf-8") if raw_send is not None else b""
            if payload:
                _sock.sendall(payload)
        except Exception:
            _has_error = True
    _last_send_trig = trig_now

    CONNECTED = bool(_is_connected)
    ERROR = bool(_has_error)
    RECV_DATA = str(_latest_recv)
    if _new_data_flag:
        DATA_RCVD = True
        _new_data_flag = False
    else:
        DATA_RCVD = False

END_FUNCTION_BLOCK