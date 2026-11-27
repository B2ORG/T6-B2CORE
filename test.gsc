#define ASSERT_SUCCESS(__a, __exp) printf("!^2ASSERTION SUCCESS^7: it " + __a + " -> " + __exp);
#define ASSERT_FAILED(__a, __exp) printf("!^1ASSERTION FAILED^7: it " + __a + " -> " + __exp);
#define CORE_SCRIPT "b2core"
#define IS_TRUE(__val) (isdefined(__val) && (__val))
#define RICH_PRINT(__txt) printf("" + gettime() + " [^4TEST MSG^7]: " + __txt);
#define STOP_ON_FAILURE

#inline core\b2core;

init()
{
    level.b2_test_failed = false;
    test_b2_flags();
    test_string_explode();
    test_hashing_strings();
    test_dvar_api();
}

/*
 **********************************************************************
 ***************************** ASSERTIONS *****************************
 **********************************************************************
*/

private it(assertion, result, should_be, ctx = [])
{
    if (level.b2_test_failed)
    {
#ifdef STOP_ON_FAILURE
        return;
#endif
    }
    if (result != should_be)
    {
        level.b2_test_failed = true;
        ASSERT_FAILED(assertion, t_sstr(result) + " != " + t_sstr(should_be) + " | " + t_sstr(ctx));
        debugbox("it " + assertion);
        return false;
    }
    ASSERT_SUCCESS(assertion, t_sstr(result) + " == " + t_sstr(should_be) + " | " + t_sstr(ctx));
    return true;
}

private it_is_not(assertion, result, should_not_be, ctx = [])
{
    if (level.b2_test_failed)
    {
#ifdef STOP_ON_FAILURE
        return;
#endif
    }
    if (result == should_not_be)
    {
        level.b2_test_failed = true;
        ASSERT_FAILED(assertion, t_sstr(result) + " == " + t_sstr(should_not_be) + " | " + t_sstr(ctx));
        debugbox("it " + assertion);
        return false;
    }
    ASSERT_SUCCESS(assertion, t_sstr(result) + " != " + t_sstr(should_not_be) + " | " + t_sstr(ctx));
    return true;
}

private it_is_defined(assertion, is_defined, ctx = [])
{
    if (level.b2_test_failed)
    {
#ifdef STOP_ON_FAILURE
        return;
#endif
    }
    if (!isdefined(is_defined))
    {
        level.b2_test_failed = true;
        ASSERT_FAILED(assertion, "undefined" + " | " + t_sstr(ctx));
        debugbox("it " + assertion);
        return false;
    }
    ASSERT_SUCCESS(assertion, t_sstr(is_defined) + " | " + t_sstr(ctx));
    return true;
}

/*
 **********************************************************************
 ******************************* UTILS ********************************
 **********************************************************************
*/

private t_sstr(value)
{
    switch (typeof(value))
    {
        case "string":
        case "locatized string":
        case "hash":
        case "vector":
        case "float":
        case "int":
            return "" + value;
        case "entity":
        case "removed entity":
            if (value maps\mp\zombies\_zm_utility::is_player())
                return "<player:" + t_sstr(value.name) + "(" + t_sstr(value.entity_num) + ")>";
            if ((isstring(value.classname) && value.classname == "script_vehicle") || isvehicle(value))
                return "<vehicle:" + t_sstr(value.model) + ">";
            if (IS_ZOMBIE(value))
                return "<zombie:" + t_sstr(value.model) + ">";
            if (typeof(value) == typeof(level) && value == level)
                return "<level:" + t_sstr(level.script) + ">";
            return "<entity:" + t_entity_field(value) + ">";
        case "struct":
            if (typeof(value) == typeof(level) && value == level)
                return "<level:" + t_sstr(level.script) + ">";
        case "array":
            return t_json_encode(value);
        case "function":
            return "<function:" + t_sstr(getfunctionname(value)) + ">";
        default:
            return "<" + typeof(value) + ">";
    }
}

private t_entity_field(ent)
{
    if (isdefined(ent.name) && ent.name.size > 0)
    {
        return "name=" + ent.name;
    }
    if (isdefined(ent.model) && ent.model.size > 0)
    {
        return "model=" + ent.model;
    }
    if (isdefined(ent.script_noteworthy) && ent.script_noteworthy.size > 0)
    {
        return "script_noteworthy=" + ent.script_noteworthy;
    }
    if (isdefined(ent.entity_num) && ent.entity_num.size > 0)
    {
        return "entity_num=" + ent.entity_num;
    }
    if (isdefined(ent.targetname) && ent.targetname.size > 0)
    {
        return "targetname=" + ent.targetname;
    }
    return "[" + (typeof(ent) == "removed entity" ? "removed entity" : t_sstr(ent getfieldkeys())) + "]";
}

private t_json_encode(object, _depth = 0)
{
    if (_depth > 3)
    {
        return "";
    }

    switch (typeof(object))
    {
        case "array":
            proxy_object = object;
            break;
        case "struct":
            proxy_object = [];
            foreach (s_key in getstructkeys(object))
            {
                proxy_object[s_key] = structget(object, s_key);
            }
            break;
        case "entity":
            proxy_object = [];
            foreach (e_key in object getfieldkeys())
            {
                proxy_object[e_key] = object getfield(e_key);
            }
            break;
        case "vector":
            return "[" + t_sstr(object[0]) + ", " + t_sstr(object[1]) + ", " + t_sstr(object[2]) + "]";
        default:
            if (_depth > 0)
            {
                return t_sstr(object);
            }
            proxy_object = array(object);
    }

    is_list = true;
    encoded = "[";
    last_int_key = -1;
    foreach (k, v in proxy_object)
    {
        if (isint(k) && k == last_int_key + 1)
        {
            last_int_key++;
            continue;
        }

        is_list = false;
        encoded = "{";
        break;
    }

    foreach (k, v in proxy_object)
    {
        /* Doing it here prevents adding the comma at the last item */
        if (encoded.size > 1)
        {
            encoded += ", ";
        }

        /* Handle key first */
        encode_data = [];
        encode_data["key"] = is_list ? "" : ("\"" + k + "\": ");
        encode_data["prefix"] = "";
        encode_data["suffix"] = "";

        /* Then handle values */
        // DEBUG("Value for key (" + k + ") " + _encode_basic(v) + " type: " + typeof(v));
        switch (typeof(v))
        {
            case "undefined":
                encode_data["value"] = "null";
                break;
            case "string":
            case "localized string":
            case "hash":
                encode_data["prefix"] = "\"";
                encode_data["suffix"] = "\"";
            case "float":
            case "int":
            case "vector":
            case "function":
                encode_data["value"] = t_sstr(v);
                break;
            case "struct":
            case "entity":
            case "removed entity":
            case "array":
                encode_data["value"] = t_json_encode(v, _depth + 1);
                break;
            default:
                encode_data["value"] = "<" + typeof(v) + ">";
        }

        str_size = encode_data["prefix"].size + encode_data["suffix"].size + encode_data["value"].size;
        if (str_size > 8191)
        {
            encode_data["prefix"] = "\"";
            encode_data["suffix"] = "\"";
            encode_data["value"] = "<" + t_sstr(typeof(v)) + ":" + t_sstr(encode_data["value"].size) + ">";
        }

        encoded += encode_data["key"] + encode_data["prefix"] + encode_data["value"] + encode_data["suffix"];
    }

    return is_list ? (encoded + "]") : (encoded + "}");
}

private finite_loop(loop, id = "")
{
    level endon("end_test_case" + id);
    self [[loop]]();
}

private noop1(a0, a1, a2, a3, a4, a5, a6, a7, a8, a9)
{

}

private noop2(a0, a1, a2, a3, a4, a5, a6, a7, a8, a9)
{

}

/*
 **********************************************************************
 ***************************** TEST CASES *****************************
 **********************************************************************
*/

test_b2_flags()
{
    waittillframeend;

    b2_flag = getfunction(CORE_SCRIPT, "b2_flag");
    b2_flag_set = getfunction(CORE_SCRIPT, "b2_flag_set");
    b2_flag_clear = getfunction(CORE_SCRIPT, "b2_flag_clear");
    b2_flag_wait = getfunction(CORE_SCRIPT, "b2_flag_wait");
    b2_flag_waitopen = getfunction(CORE_SCRIPT, "b2_flag_waitopen");
    b2_flag_wait_timeout = getfunction(CORE_SCRIPT, "b2_flag_wait_timeout");
    b2_flag_waitopen_timeout = getfunction(CORE_SCRIPT, "b2_flag_waitopen_timeout");
    it_is_defined("sees function b2_flag", b2_flag);
    it_is_defined("sees function b2_flag_set", b2_flag_set);
    it_is_defined("sees function b2_flag_clear", b2_flag_clear);
    it_is_defined("sees function b2_flag_wait", b2_flag_wait);
    it_is_defined("sees function b2_flag_waitopen", b2_flag_waitopen);
    it_is_defined("sees function b2_flag_wait_timeout", b2_flag_wait_timeout);
    it_is_defined("sees function b2_flag_waitopen_timeout", b2_flag_waitopen_timeout);

    level.b2_flag = 4;
    it_is_not("doesn't detect an unset flag", [[b2_flag]](8), true);
    it("detects a set flag", [[b2_flag]](4), 4);
    [[b2_flag_set]](8);
    it("correctly set a flag", [[b2_flag]](8), 8);
    [[b2_flag_clear]](4);
    it_is_not("correctly unset a flag", [[b2_flag]](4), 4);
    t = gettime();
    common_scripts\utility::delay_thread(0.25, b2_flag_set, 16);
    [[b2_flag_wait]](16);
    it(
        "correctly waits for a flag",
        BOOL(gettime() == (t + 250) && [[b2_flag]](16)),
        true,
        array(gettime(), t, [[b2_flag]](16))
    );
    t = gettime();
    common_scripts\utility::delay_thread(0.25, b2_flag_clear, 8);
    [[b2_flag_waitopen]](8);
    it(
        "correctly waits for opening a flag",
        BOOL(gettime() == (t + 250) && ![[b2_flag]](8)),
        true,
        array(gettime(), t, [[b2_flag]](8))
    );
    t = gettime();
    common_scripts\utility::delay_thread(1, b2_flag, 32);
    [[b2_flag_wait_timeout]](32, 250);
    it(
        "correctly times out while waiting for a flag",
        BOOL(gettime() == (t + 250) && ![[b2_flag]](32)),
        true,
        array(gettime(), t, [[b2_flag]](32))
    );
    t = gettime();
    common_scripts\utility::delay_thread(1, b2_flag_clear, 16);
    [[b2_flag_waitopen_timeout]](16, 250);
    it(
        "correctly times out while waiting for opening a flag",
        BOOL(gettime() == (t + 250) && [[b2_flag]](16)),
        true,
        array(gettime(), t, [[b2_flag]](16))
    );
    [[b2_flag_set]](64 | 128 | 256);
    it("correctly detects composed flags that are set", [[b2_flag]](64 | 128), 64 | 128);
    it_is_not("correctly refuses composed flag that isn't fully set", [[b2_flag]](64 | 512), 64 | 512);
    [[b2_flag_clear]](128 | 256);
    it_is_not("correctly clears composed flags that were set", [[b2_flag]](128 | 256), 128 | 256);
    [[b2_flag_clear]](64 | 512);
    it_is_not("doesn't accidently set bits on", [[b2_flag]](512), 512);
    wait 0.8;
    level.b2_flag = 0;
}

test_string_explode()
{
    waittillframeend;

    fn = getfunction(CORE_SCRIPT, "string_explode");
    it_is_defined("sees function string_explode", fn);
    it(
        "separates string into multiple tokens using size 1 separator",
        t_json_encode([[fn]]("2", "12121")),
        t_json_encode(array("1", "1", "1"))
    );
    it(
        "leaves empty token between 2 separators",
        t_json_encode([[fn]]("2", "122121")),
        t_json_encode(array("1", "", "1", "1"))
    );
    it(
        "respects empty tokens at the edges when string starts or ends with separators",
        t_json_encode([[fn]]("2", "21212")),
        t_json_encode(array("", "1", "1", ""))
    );
    it(
        "separates string into multiple tokens using size >1 separators without losing characters",
        t_json_encode([[fn]]("34", "13445346634")),
        t_json_encode(array("1", "45", "66", ""))
    );
    it(
        "respects max token bound",
        t_json_encode([[fn]]("2", "121212121", 3)),
        t_json_encode(array("1", "1", "12121"))
    );
}

test_hashing_strings()
{
    waittillframeend;

    fn = getfunction(CORE_SCRIPT, "crc32");
    it_is_defined("sees function crc32", fn);
    it("correctly hashes string 1 '40 0'", [[fn]]("40 0"), STR_HASH_40_0);
}

test_dvar_api()
{
    waittillframeend;

    player = level.players[0];

    dvar_watcher = getfunction(CORE_SCRIPT, "b2_dvar_watcher");
    cvar_watcher = getfunction(CORE_SCRIPT, "b2_cvar_watcher");
    it_is_defined("sees function b2_dvar_watcher", dvar_watcher);
    it_is_defined("sees function b2_cvar_watcher", cvar_watcher);
    thread finite_loop(dvar_watcher);
    player thread finite_loop(cvar_watcher);

    set_and_subscribe_dvar = getfunction(CORE_SCRIPT, "set_and_observe_dvar");
    observe_cvar = getfunction(CORE_SCRIPT, "observe_cvar");
    await_cvar = getfunction(CORE_SCRIPT, "await_cvar");
    callback_dvar = getfunction(CORE_SCRIPT, "ondvarchanged_callback");
    callback_cvar = getfunction(CORE_SCRIPT, "onclientdvarchanged_callback");
    it_is_defined("sees function set_and_observe_dvar", set_and_subscribe_dvar);
    it_is_defined("sees function observe_cvar", observe_cvar);
    it_is_defined("sees function await_cvar", await_cvar);
    it_is_defined("sees function ondvarchanged_callback", callback_dvar);
    it_is_defined("sees function onclientdvarchanged_callback", callback_cvar);

    it("can read whitelisted cvar", player [[await_cvar]]("cg_fov"), getdvar("cg_fov"));
    [[callback_dvar]](::noop1);
    [[callback_dvar]](::noop2);
    it("added dvar callbacks", level._b2_dvarchangedcallbacks.size, 2);
    [[callback_cvar]](::noop1);
    [[callback_cvar]](::noop2);
    it("added cvar callbacks", level._b2_cvarchangedcallbacks.size, 2);

    player setclientdvar("scr_b2_test_case1", 0);
    [[callback_cvar]](::_cvar_callback);
    player [[observe_cvar]]("scr_b2_test_case1");
    player setclientdvar("scr_b2_test_case1", 1);
    // timeout 500ms
    for (tick = 0; tick < 10 && !isdefined(level._b2test_cvar_callback_hit); tick++)
    {
        wait 0.05;
    }
    it("registered the 'scr_b2_test_case1' cvar change", BOOL(is_true(level._b2test_cvar_callback_hit)), true);
    it(
        "registered correct values in cvar callback",
        BOOL(isdefined(level._b2test_last_cvar_callback_payload) && level._b2test_last_cvar_callback_payload[0] == "scr_b2_test_case1" && level._b2test_last_cvar_callback_payload[1] == "1"),
        true
    );

    [[callback_dvar]](::_dvar_callback);
    [[set_and_subscribe_dvar]]("b2_test_case2", 0);
    setdvar("b2_test_case2", 1);
    // timeout 500ms
    for (tick = 0; tick < 10 && !isdefined(level._b2test_dvar_callback_hit); tick++)
    {
        wait 0.05;
    }
    it("registered the 'b2_test_case2' dvar change in a dvar callback", BOOL(is_true(level._b2test_dvar_callback_hit)), true);
    it(
        "registered correct values in dvar callback",
        BOOL(isdefined(level._b2test_last_dvar_callback_payload) && level._b2test_last_dvar_callback_payload[0] == "b2_test_case2" && level._b2test_last_dvar_callback_payload[1] == "1"),
        true
    );

    wait 0.05;
    level._b2_dvarchangedcallbacks = [];
    level._b2_cvarchangedcallbacks = [];
    level notify("end_test_case");
}

private _dvar_callback(dvar, new_value, old_value, is_registered, is_latched)
{
    RICH_PRINT("enter _dvar_callback " + dvar + " " + new_value + " " + old_value);
    if (!isdefined(level._b2test_dvar_callback_hit))
    {
        level._b2test_dvar_callback_hit = 0;
    }
    level._b2test_dvar_callback_hit++;
    level._b2test_last_dvar_callback_payload = array(dvar, new_value, old_value, is_registered, is_latched);
}

private _cvar_callback(dvar, new_value, old_value, is_registered, is_latched)
{
    RICH_PRINT("enter _cvar_callback " + dvar + " " + new_value + " " + old_value);
    if (!isdefined(level._b2test_cvar_callback_hit))
    {
        level._b2test_cvar_callback_hit = 0;
    }
    level._b2test_cvar_callback_hit++;
    level._b2test_last_cvar_callback_payload = array(dvar, new_value, old_value, is_registered, is_latched);
}
