FUNCTION_BLOCK MQTT_CLIENT_FB
  VAR_INPUT
    ENABLE : BOOL;
    BROKER : STRING;
    PORT : INT;
    PUB_TOPIC : STRING;
    PUB_MSG : STRING;
    PUB_TRIG : BOOL;
    SUB_TOPIC : STRING;
  END_VAR
  VAR_OUTPUT
    CONNECTED : BOOL;
    SUB_MSG : STRING;
    MSG_RCVD : BOOL;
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

from multiprocessing import shared_memory
import struct
import time
import os
import paho.mqtt.client as mqtt

# Persistent state across PLC scan cycles
_client = None
_is_connected = False
_has_error = False
_last_pub_trig = False
_latest_sub_msg = ""
_new_msg_flag = False
_subscribed_topic = ""


def _on_connect(client, userdata, flags, reason_code, properties):
    global _is_connected, _has_error, _subscribed_topic
    if reason_code == 0:
        _is_connected = True
        _has_error = False
        if _subscribed_topic:
            client.subscribe(_subscribed_topic)
    else:
        _is_connected = False
        _has_error = True


def _on_disconnect(client, userdata, disconnect_flags, reason_code, properties):
    global _is_connected
    _is_connected = False


def _on_message(client, userdata, msg):
    global _latest_sub_msg, _new_msg_flag
    try:
        _latest_sub_msg = msg.payload.decode("utf-8", errors="replace")
        _new_msg_flag = True
    except Exception:
        pass


def block_init():
    # global ENABLE, BROKER, PORT, PUB_TOPIC, PUB_MSG, PUB_TRIG, SUB_TOPIC
    global _client, _is_connected, _has_error, _last_pub_trig, _latest_sub_msg, _new_msg_flag, _subscribed_topic
    _client = None
    _is_connected = False
    _has_error = False
    _last_pub_trig = False
    _latest_sub_msg = ""
    _new_msg_flag = False
    _subscribed_topic = ""


def block_loop():
    global _client, _is_connected, _has_error, _last_pub_trig, _latest_sub_msg, _new_msg_flag, _subscribed_topic
    global CONNECTED, SUB_MSG, MSG_RCVD, ERROR
    # 1. Handle ENABLE = FALSE (clean shutdown)
    if not ENABLE:
        if _client is not None:
            try:
                _client.loop_stop()
                _client.disconnect()
            except Exception:
                pass
            _client = None
        _is_connected = False
        _has_error = False
        _last_pub_trig = False
        CONNECTED = False
        MSG_RCVD = False
        ERROR = False
        return

    # 2. Initialize and connect once when ENABLE becomes TRUE
    if _client is None:
        try:
            _subscribed_topic = str(SUB_TOPIC).strip()
            _client = mqtt.Client(mqtt.CallbackAPIVersion.VERSION2)
            _client.on_connect = _on_connect
            _client.on_disconnect = _on_disconnect
            _client.on_message = _on_message

            # Optional: uncomment below if your broker requires authentication
            # _client.username_pw_set("username", "password")

            broker_host = str(BROKER).strip() or "127.0.0.1"
            broker_port = int(PORT) if int(PORT) > 0 else 1883

            _client.connect_async(broker_host, broker_port, keepalive=60)
            _client.loop_start()
        except Exception:
            _has_error = True
            _client = None

    # 3. Handle dynamic SUB_TOPIC change while connected
    current_sub = str(SUB_TOPIC).strip()
    if _is_connected and _client is not None and current_sub != _subscribed_topic:
        try:
            if _subscribed_topic:
                _client.unsubscribe(_subscribed_topic)
            if current_sub:
                _client.subscribe(current_sub)
            _subscribed_topic = current_sub
        except Exception:
            _has_error = True

    # 4. Publish on rising edge of PUB_TRIG
    trig_now = bool(PUB_TRIG)
    if trig_now and not _last_pub_trig and _is_connected and _client is not None:
        try:
            topic = str(PUB_TOPIC).strip()
            payload = str(PUB_MSG)
            if topic:
                info = _client.publish(topic, payload, qos=0)
                if info.rc != mqtt.MQTT_ERR_SUCCESS:
                    _has_error = True
        except Exception:
            _has_error = True
    _last_pub_trig = trig_now

    # 5. Update PLC Output Pins
    CONNECTED = _is_connected
    ERROR = _has_error
    if _new_msg_flag:
        SUB_MSG = _latest_sub_msg
        MSG_RCVD = True
        _new_msg_flag = False
    else:
        SUB_MSG = _latest_sub_msg
        MSG_RCVD = False



END_FUNCTION_BLOCK