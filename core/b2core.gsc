#include common_scripts\utility;
#include maps\mp\gametypes_zm\_hud_util;
#include maps\mp\zombies\_zm_perks;
#include maps\mp\zombies\_zm_stats;
#include maps\mp\zombies\_zm_utility;
#include maps\mp\_utility;

#inline core\b2;
#inline core\b2core;

detour_safe(namespace, func, replacement, priority = 0)
{
    tracer(namespace, func, replacement, priority);
    fn = getfunction(namespace, func);
    if (IS_FUNCTION(fn))
    {
        replacefunc(fn, replacement, priority);
    }
    else
    {
        DEBUG(str_format("failed detour for %s::%s", namespace, func));
    }
}

/*
 **********************************************************************
 ************************** STATE MANAGEMENT **************************
 **********************************************************************
*/

b2_flag(flag)
{
    tracer(flag);
    if (!isdefined(level.b2_flag))
    {
        level.b2_flag = 0;
    }
    if (typeof(flag) != "int")
    {
        ERROR(str_format(S_B2_FLAG_PARAM, getcallstack()[0]));
        return false;
    }
    return (level.b2_flag & flag) == flag ? flag : false;
}

b2_flag_set(flag)
{
    tracer(flag);
    if (!isdefined(level.b2_flag))
    {
        level.b2_flag = 0;
    }
    if (typeof(flag) != "int")
    {
        ERROR(str_format(S_B2_FLAG_PARAM, getcallstack()[0]));
        return;
    }
    level.b2_flag |= int(flag);
}

b2_flag_clear(flag)
{
    tracer(flag);
    if (!isdefined(level.b2_flag))
    {
        level.b2_flag = 0;
    }
    if (typeof(flag) != "int")
    {
        ERROR(str_format(S_B2_FLAG_PARAM, getcallstack()[0]));
        return;
    }
    level.b2_flag = level.b2_flag & ~int(flag);
}

b2_flag_wait(flag)
{
    tracer(flag);
    if (!isdefined(level.b2_flag))
    {
        level.b2_flag = 0;
    }
    if (typeof(flag) != "int")
    {
        ERROR(str_format(S_B2_FLAG_PARAM, getcallstack()[0]));
        return;
    }
    while (!b2_flag(flag))
    {
        wait 0.05;
        waittillframeend;
    }
}

b2_flag_waitopen(flag)
{
    tracer(flag);
    if (!isdefined(level.b2_flag))
    {
        level.b2_flag = 0;
    }
    if (typeof(flag) != "int")
    {
        ERROR(str_format(S_B2_FLAG_PARAM, getcallstack()[0]));
        return;
    }
    while (b2_flag(flag))
    {
        wait 0.05;
        waittillframeend;
    }
}

b2_flag_wait_timeout(flag, timeout_ms)
{
    tracer(flag, timeout_ms);
    if (!isdefined(level.b2_flag))
    {
        level.b2_flag = 0;
    }
    if (typeof(flag) != "int")
    {
        ERROR(str_format(S_B2_FLAG_PARAM, getcallstack()[0]));
        return;
    }
    start = gettime();
    while (!b2_flag(flag))
    {
        if (start + timeout_ms <= gettime())
        {
            break;
        }
        wait 0.05;
        waittillframeend;
    }
}

b2_flag_waitopen_timeout(flag, timeout_ms)
{
    tracer(flag, timeout_ms);
    if (!isdefined(level.b2_flag))
    {
        level.b2_flag = 0;
    }
    if (typeof(flag) != "int")
    {
        ERROR(str_format(S_B2_FLAG_PARAM, getcallstack()[0]));
        return;
    }
    start = gettime();
    while (b2_flag(flag))
    {
        if (start + timeout_ms <= gettime())
        {
            break;
        }
        wait 0.05;
        waittillframeend;
    }
}

b2_has(key)
{
    if (!isdefined(level._b2))
    {
        level._b2 = [];
    }
    return isdefined(level._b2[key]);
}

b2_get(key, on_undefined = undefined)
{
    if (!isdefined(level._b2))
    {
        level._b2 = [];
    }
    return isdefined(level._b2[key]) ? level._b2[key] : on_undefined;
}

b2_set(key, value)
{
    if (!isdefined(level._b2))
    {
        level._b2 = [];
    }
    level._b2[key] = value;
}

b2_free(key)
{
    if (!isdefined(level._b2))
    {
        level._b2 = [];
    }
    level._b2[key] = undefined;
}

/*
 **********************************************************************
 ******************************* STATS ********************************
 **********************************************************************
*/

update_bit_weaponlocker_stat(stat, map, bit, unset = false)
{
    tracer(stat, map, bit);
    if (!self is_player())
    {
        ERROR(str_format(S_MUST_BE_CALLED_ON_A_PLAYER, getcallstack()[0]));
        return;
    }
    value = self get_map_weaponlocker_stat(stat, map);
    self set_map_weaponlocker_stat(stat, unset ? value & ~bit : value | bit, map);
}

/*
 **********************************************************************
 ***************************** HUD HELPERS ****************************
 **********************************************************************
*/

generate_watermark(text, color = (1, 1, 1), alpha_override = 0.33)
{
    tracer(text, color, alpha_override);
    if (!isdefined(level.b2_watermark_slot_allocation))
    {
        level.b2_watermark_slot_allocation = 0;
    }
    open_slot = 0;
    for (i = 0; i < 11; i++)
    {
        bits = i > 0 ? 1 << i : 1;
        if (level.b2_watermark_slot_allocation & bits)
        {
            continue;
        }
        open_slot = i;
        break;
    }

    level.b2_watermark_slot_allocation |= open_slot > 0 ? 1 << open_slot : 1;

    watermark = createserverfontstring("objective" , 1.2);
    watermark setpoint("CENTER", "TOP", SLOT_ARRAY[open_slot], -5);
    watermark.color = color;
    watermark settextunlimited(text);
    watermark.alpha = alpha_override;
    watermark.hidewheninmenu = 0;
}

generate_temp_watermark(kill_on, text, color = (1, 1, 1), alpha_override = 0.33)
{
    tracer(kill_on, text, color, alpha_override);
    open_slot = undefined;
    allocated = b2_get(B2KEY_TWATERMARK, 0);
    bits = 0;
    for (i = 0; i < 11; i++)
    {
        bits = i > 0 ? 1 << i : 1;
        if (allocated & bits)
        {
            continue;
        }
        open_slot = i;
        break;
    }
    if (!isdefined(open_slot))
    {
        ERROR(S_TWATERMARK_SLOTS);
        return;
    }

    b2_set(B2KEY_TWATERMARK, allocated | bits);

    twatermark = createserverfontstring("objective" , 1.2);
    twatermark setpoint("CENTER", "TOP", SLOT_ARRAY[open_slot], -17);
    twatermark.color = color;
    twatermark settextunlimited(text);
    twatermark.alpha = alpha_override;
    twatermark.hidewheninmenu = 0;

    twatermark thread twatermark_destroy_hud(kill_on, bits);
}

private twatermark_destroy_hud(kill_on, hud_bits_allocated)
{
    tracer(kill_on);
    while (level.round_number < kill_on)
    {
        level waittill("end_of_round");
    }

    if (isdefined(self))
    {
        self fadeovertime(2);
        self.alpha = 0;
    }
    wait 2;
    if (isdefined(self))
    {
        self destroy_hud();
    }

    currently_allocated = b2_get(B2KEY_TWATERMARK, 0);
    if (currently_allocated & ~hud_bits_allocated)
    {
        b2_set(B2KEY_TWATERMARK, currently_allocated & ~hud_bits_allocated);
    }
    else
    {
        b2_free(B2KEY_TWATERMARK);
    }
}

/*
 **********************************************************************
 ****************************** PRINTING ******************************
 **********************************************************************
*/

print_scheduler(content, player = undefined, delay = 0)
{
    tracer(content, player, delay);

    if (isdefined(player) && isplayer(player))
    {
        player thread player_print_scheduler(content, delay);
    }
    else
    {
        array_thread(get_players(), ::player_print_scheduler, content, delay);
    }
}

player_print_scheduler(content, delay)
{
    tracer(content, delay);
    if (!self is_player())
    {
        ERROR(str_format(S_MUST_BE_CALLED_ON_A_PLAYER, getcallstack()[0]));
        return;
    }
    self endon("disconnect");

    max_lines = max(1, self ishost() ? getdvarint(S_CON_GAMEMSGWINDOW) : GAME_MSG_WINDOW_LINE_COUNT);
    while ((delay > 0) || (isdefined(self.b2_scheduled_prints) && self.b2_scheduled_prints >= max_lines))
    {
        if (delay > 0)
        {
            delay -= 0.05;
        }
        wait 0.05;
    }

    if (isdefined(self.b2_scheduled_prints))
    {
        self.b2_scheduled_prints++;
    }
    else
    {
        self.b2_scheduled_prints = 1;
    }

    self iprintln(content);
    wait getdvarfloat(S_CON_GAMEMSGWINDOW_FADEIN) + getdvarfloat(S_CON_GAMEMSGWINDOW_TIME) + getdvarfloat(S_CON_GAMEMSGWINDOW_FADEOUT);
    self.b2_scheduled_prints--;

    if (self.b2_scheduled_prints <= 0)
    {
        self.b2_scheduled_prints = undefined;
    }
}

/*
 **********************************************************************
 ***************************** DEVELOPMENT ****************************
 **********************************************************************
*/

tracer(a0 = SENTINEL, a1 = SENTINEL, a2 = SENTINEL, a3 = SENTINEL, a4 = SENTINEL, a5 = SENTINEL, a6 = SENTINEL, a7 = SENTINEL, a8 = SENTINEL, a9 = SENTINEL)
{
#ifdef TRACER
    if (!isdefined(level.b2_flag))
    {
        level.b2_flag = 0;
    }
    if (level.b2_flag & FLAG_NOTRACE)
    {
        return;
    }
    if (!(level.b2_flag & FLAG_TRACE_CLEARED))
    {
        level.b2_flag |= FLAG_TRACE_CLEARED;
        clear_tracer();
    }
    level.b2_flag |= FLAG_NOTRACE;
    cs = getcallstack();
    arrayremoveindex(cs, 0);

    has_args = !EQ(a0, SENTINEL);
    is_method = !EQ(self, level);
    suffix = has_args || is_method ? " (" : " ()\n";
    f = fs_fopen(TRACE_FILE, S_APPEND);
    fs_write(
        f,
        format_time(gettime() - getstarttime(), TIME_MSSVV)
            + S_TRACER
            + sstr(array_implode(", ", cs))
            + suffix
    );
    if (is_method)
    {
        fs_write(f, "\n\tON ");
        fs_write(f, sstr(self));
    }

    if (!EQ(a0, SENTINEL))
    {
        fs_write(f, "\n\t");
        fs_write(f, sstr(a0));
    }
    if (!EQ(a1, SENTINEL))
    {
        fs_write(f, "\n\t");
        fs_write(f, sstr(a1));
    }
    if (!EQ(a2, SENTINEL))
    {
        fs_write(f, "\n\t");
        fs_write(f, sstr(a2));
    }
    if (!EQ(a3, SENTINEL))
    {
        fs_write(f, "\n\t");
        fs_write(f, sstr(a3));
    }
    if (!EQ(a4, SENTINEL))
    {
        fs_write(f, "\n\t");
        fs_write(f, sstr(a4));
    }
    if (!EQ(a5, SENTINEL))
    {
        fs_write(f, "\n\t");
        fs_write(f, sstr(a5));
    }
    if (!EQ(a6, SENTINEL))
    {
        fs_write(f, "\n\t");
        fs_write(f, sstr(a6));
    }
    if (!EQ(a7, SENTINEL))
    {
        fs_write(f, "\n\t");
        fs_write(f, sstr(a7));
    }
    if (!EQ(a8, SENTINEL))
    {
        fs_write(f, "\n\t");
        fs_write(f, sstr(a8));
    }
    if (!EQ(a9, SENTINEL))
    {
        fs_write(f, "\n\t");
        fs_write(f, sstr(a9));
    }

    if (has_args || is_method)
    {
        fs_write(f, "\n)\n");
    }
    fs_fclose(f);
    level.b2_flag &= ~FLAG_NOTRACE;
#endif
}

private clear_tracer()
{
#if defined(TRACER) && defined(TRACE_FILE)
    f = fs_fopen(TRACE_FILE, S_WRITE);
    fs_write(f, "");
    fs_fclose(f);
#endif
}

/*
 **********************************************************************
 ************************** SCALAR OPERATIONS *************************
 **********************************************************************
*/

format_time(time_ms, format)
{
    time_raw = time_ms;

    time_s = int(time_ms / 1000);
    time_ms = time_ms % 1000;

    time_m = int(time_s / 60);
    time_s = time_s % 60;

    time_h = int(time_m / 60);
    time_m = time_m % 60;

    switch (format)
    {
        case TIME_MMSSVV:
            time_m += time_h * 60;
            return zfill(time_m) + ":" + zfill(time_s) + "." + zfill(time_ms);
        case TIME_MSSVV:
            time_m += time_h * 60;
            return zfill(time_m, 1) + ":" + zfill(time_s) + "." + zfill(time_ms);
        case TIME_MMSS:
            time_m += time_h * 60;
            return zfill(time_m) + ":" + zfill(time_s);
        case TIME_HHMMSSVV:
            return zfill(time_h) + ":" + zfill(time_m) + ":" + zfill(time_s) + "." + zfill(time_ms);
        case TIME_HMMSSVV:
            return zfill(time_h, 1) + ":" + zfill(time_m) + ":" + zfill(time_s) + "." + zfill(time_ms);
        case TIME_AUTO:
            return time_h > 0
                ? zfill(time_h, 1) + ":" + zfill(time_m) + ":" + zfill(time_s)
                : zfill(time_m, 1) + ":" + zfill(time_s);
        case TIME_AUTO_MS:
            return time_h > 0
                ? zfill(time_h, 1) + ":" + zfill(time_m) + ":" + zfill(time_s) + "." + zfill(time_ms)
                : zfill(time_m, 1) + ":" + zfill(time_s) + "." + zfill(time_ms);
    }
}

zfill(number, num_of_characters = 2)
{
    tracer(number, num_of_characters);
    prefix = "";
    for (i = 0; i < 16 && str_format(S_FORMAT + S_FORMAT, prefix, number).size < num_of_characters; i++)
    {
        prefix += "0";
    }
    return prefix + number;
}

str_format(string, a1 = SENTINEL, a2 = SENTINEL, a3 = SENTINEL, a4 = SENTINEL, a5 = SENTINEL, a6 = SENTINEL, a7 = SENTINEL, a8 = SENTINEL, a9 = SENTINEL, a10 = SENTINEL)
{
    tracer(string, array(a1, a2, a3, a4, a5, a6, a7, a8, a9, a10));
    if (!isdefined(string))
    {
        ERROR(str_format(S_STRFORMAT_DOES_NOT_SUPPORT, "undefined"));
        return "";
    }
    switch (typeof(string))
    {
        case "int":
        case "float":
            string = "" + string;
            break;
        case "string":
            break;
        default:
            ERROR(str_format(S_STRFORMAT_DOES_NOT_SUPPORT, typeof(string)));
            return "";
    }

    split = [];
    buffer = "";
    wildcard = false;
    for (i = 0; i < string.size; i++)
    {
        if (wildcard && string[i] == "s")
        {
            split[split.size] = buffer;
            buffer = "";
            wildcard = false;
            continue;
        }
        if (string[i] == "%")
        {
            wildcard = true;
            continue;
        }
        wildcard = false;
        buffer += string[i];
    }
    args = array(a1, a2, a3, a4, a5, a6, a7, a8, a9, a10);
    concat = "";
    for (j = 0; j < min(split.size, 10); j++)
    {
        concat += split[j];
        if (j < 10 && sstr(args[j]) != SENTINEL)
        {
            concat += sstr(args[j]);
        }
    }
    concat += buffer;

    /* Append unused args to the end */
    for (j = j; j < args.size; j++)
    {
        if (sstr(args[j]) != SENTINEL)
        {
            concat += " " + sstr(args[j]);
        }
    }

    return concat;
}

array_unique(arr, preserve_keys = true)
{
    tracer(arr, preserve_keys);
    deduplicated = [];
    for (k = getfirstarraykey(arr); isdefined(k); k = getnextarraykey(arr, k))
    {
        if (isinarray(deduplicated, arr[k]))
        {
            continue;
        }
        deduplicated[preserve_keys ? k : deduplicated.size] = arr[k];
    }
    return deduplicated;
}

array_implode(separator, arr)
{
    tracer(separator, arr);
    if (arr.size == 0)
    {
        return "";
    }

    str = "";
    first = true;
    for (k = getfirstarraykey(arr); isdefined(k); k = getnextarraykey(arr, k))
    {
        str += first ? sstr(arr[k]) : separator + sstr(arr[k]);
        first = false;
    }
    return str;
}

string_explode(separator, string, limit = 0)
{
    tracer(separator, string, limit);
    if (separator == "")
    {
        return array(string);
    }
    if (!issubstr(string, separator))
    {
        return limit < 0 ? [] : array(string);
    }

    tokens = [];
    sep_len = separator.size;
    start = 0;
    for (i = 0; i <= string.size - sep_len; i++)
    {
        if (limit > 0 && tokens.size >= limit - 1)
        {
            break;
        }

        if (string[i] == separator[0] && (sep_len == 1 || getsubstr(string, i, i + sep_len) == separator))
        {
            tokens[tokens.size] = string_slice(string, start, i);
            start = i + sep_len;
            i = start - 1;
        }
    }
    tokens[tokens.size] = string_slice(string, start, string.size);

    for (n = 0; n < -limit && tokens.size > 0; n++)
    {
        tokens[tokens.size - 1] = undefined;
    }

    return tokens;
}

string_trim(string, mode = STR_TRIM_FULL)
{
    tracer(string, mode);
    if (!isstring(string))
    {
        return "";
    }
    ltrim = 0;
    rtrim = string.size;
    while (mode & STR_TRIM_LEFT && ltrim < rtrim && isinarray(array(S_NEWLINE, S_CARRIAGE, S_TAB, " "), string[ltrim]))
    {
        ltrim++;
    }
    while (mode & STR_TRIM_RIGHT && rtrim > ltrim && isinarray(array(S_NEWLINE, S_CARRIAGE, S_TAB, " "), string[rtrim - 1]))
    {
        rtrim--;
    }
    return getsubstr(string, ltrim, rtrim);
}

private string_slice(string, start, end)
{
    if (end - start < 1024)
    {
        return getsubstr(string, start, end);
    }

    out = "";
    for (p = start; p < end; p += 1023)
    {
        out += getsubstr(string, p, (end - p > 1023) ? p + 1023 : end);
    }
    return out;
}

array_shift(arr, preserve_keys = false)
{
    tracer(arr, preserve_keys);
    new_arr = [];

    for (k = getnextarraykey(arr, getfirstarraykey(arr)); isdefined(k); k = getnextarraykey(arr, k))
    {
        new_arr[preserve_keys ? k : new_arr.size] = arr[k];
    }

    return new_arr;
}

array_slice(arr, offset, length, preserve_keys = false)
{
    tracer(arr, offset, length, preserve_keys);
    sliced = [];
    if (!isdefined(length))
    {
        length = arr.size;
    }

    i = -1;
    for (k = getfirstarraykey(arr); isdefined(k); k = getnextarraykey(arr, k))
    {
        i++;
        if (i < offset)
        {
            continue;
        }
        if (sliced.size >= length)
        {
            break;
        }
        sliced[preserve_keys ? k : sliced.size] = arr[k];
    }

    return sliced;
}

call_func_with_variadic_args(callback, arg_array)
{
    tracer(callback, arg_array);
    if (isdefined(arg_array[9]))
        return self [[callback]](arg_array[0], arg_array[1], arg_array[2], arg_array[3], arg_array[4], arg_array[5], arg_array[6], arg_array[7], arg_array[8], arg_array[9]);
    if (isdefined(arg_array[8]))
        return self [[callback]](arg_array[0], arg_array[1], arg_array[2], arg_array[3], arg_array[4], arg_array[5], arg_array[6], arg_array[7], arg_array[8]);
    if (isdefined(arg_array[7]))
        return self [[callback]](arg_array[0], arg_array[1], arg_array[2], arg_array[3], arg_array[4], arg_array[5], arg_array[6], arg_array[7]);
    if (isdefined(arg_array[6]))
        return self [[callback]](arg_array[0], arg_array[1], arg_array[2], arg_array[3], arg_array[4], arg_array[5], arg_array[6]);
    if (isdefined(arg_array[5]))
        return self [[callback]](arg_array[0], arg_array[1], arg_array[2], arg_array[3], arg_array[4], arg_array[5]);
    if (isdefined(arg_array[4]))
        return self [[callback]](arg_array[0], arg_array[1], arg_array[2], arg_array[3], arg_array[4]);
    if (isdefined(arg_array[3]))
        return self [[callback]](arg_array[0], arg_array[1], arg_array[2], arg_array[3]);
    if (isdefined(arg_array[2]))
        return self [[callback]](arg_array[0], arg_array[1], arg_array[2]);
    if (isdefined(arg_array[1]))
        return self [[callback]](arg_array[0], arg_array[1]);
    if (isdefined(arg_array[0]))
        return self [[callback]](arg_array[0]);
    return self [[callback]]();
}

sstr(value)
{
    switch (SWITCH_HASH(typeof(value)))
    {
        case SW_HASH_STRING:
        case SW_HASH_LOCALIZED_STRING:
        case SW_HASH_HASH:
        case SW_HASH_VECTOR:
        case SW_HASH_FLOAT:
        case SW_HASH_INT:
            return "" + value;
        case SW_HASH_ENTITY:
        case SW_HASH_REMOVED_ENTITY:
            if (value is_player())
                return S_SSTR_PLAYER + sstr(value.name) + "(" + sstr(value.entity_num) + S_SSTR_CLOSE_DETAIL;
            if (EQ(value.classname, "script_vehicle") || isvehicle(value))
                return S_SSTR_VEHICLE + sstr(value.model) + ">";
            if (IS_ZOMBIE(value))
                return S_SSTR_ZOMBIE + sstr(value.model) + ">";
            if (EQ(value, level))
                return S_SSTR_LEVEL + sstr(level.script) + ">";
            return S_SSTR_ENTITY + entity_field(value) + ">";
        // case SW_HASH_STRUCT:
        //     if (EQ(value, level))
        //         return "<level:" + sstr(level.script) + ">";
        // case SW_HASH_ARRAY:
        //     return json_encode(value);
        case SW_HASH_FUNCTION:
            return S_SSTR_FUNCTION + sstr(getfunctionname(value)) + ">";
        default:
            return S_ARROW_OPEN + typeof(value) + S_ARROW_CLOSED;
    }
}

entity_field(ent)
{
    if (isdefined(ent.name) && ent.name.size > 0)
    {
        return "name" + "=" + ent.name;
    }
    if (isdefined(ent.model) && ent.model.size > 0)
    {
        return "model" + "=" + ent.model;
    }
    if (isdefined(ent.script_noteworthy) && ent.script_noteworthy.size > 0)
    {
        return "script_noteworthy" + "=" + ent.script_noteworthy;
    }
    if (isdefined(ent.entity_num) && ent.entity_num.size > 0)
    {
        return S_ENTITY_NUM + "=" + ent.entity_num;
    }
    if (isdefined(ent.targetname) && ent.targetname.size > 0)
    {
        return "targetname" + "=" + ent.targetname;
    }
    return "[" + (typeof(ent) == S_REMOVED_ENTITY ? S_REMOVED_ENTITY : sstr(ent getfieldkeys())) + "]";
}

naive_round(floating_point)
{
    tracer(floating_point);
    floating_point = int(floating_point * 1000);
    return floating_point / 1000;
}

number_round(floating_point, decimal_places, format)
{
    tracer(floating_point, decimal_places, format);
    if (!isdefined(decimal_places))
    {
        decimal_places = 0;
    }

    factor = int(pow(10, decimal_places));
    scaled = floating_point * factor;
    decimal = scaled - int(scaled);

    if (is_true(format))
    {
        full_scaled = int(scaled);
        full = "" + int(full_scaled / factor);
        decimal = "" + int(abs(full_scaled) % factor);

        for (i = decimal.size; i < decimal_places; i++)
        {
            decimal = "0" + decimal;
        }

        number = full;
        if (floating_point < 0 && full == "0")
            number = "-" + full;
        if (decimal_places)
            number += "." + decimal;
        return number;
    }

    if (decimal >= 0.5)
        scaled = int(scaled) + 1;
    else if (decimal <= -0.5)
        scaled = int(scaled) - 1;
    else
        scaled = int(scaled);

    return scaled / factor;
}

normalize_whitespace(str_to_normalize)
{
    tracer(str_to_normalize);
    str_started = false;
    whitespace_started = false;
    normalized = "";
    for (i = 0; i < str_to_normalize.size; i++)
    {
        if (str_to_normalize[i] == " ")
        {
            if (!str_started || whitespace_started)
            {
                continue;
            }
            normalized += " ";
            whitespace_started = true;
            continue;
        }

        str_started = true;
        whitespace_started = false;

        normalized += str_to_normalize[i];
    }

    if (normalized.size > 0 && normalized[normalized.size - 1] == " ")
    {
        normalized = getsubstr(normalized, 0, normalized.size - 1);
    }

    return normalized;
}

#ifndef VENDOR_CRC
crc32(str, initial = 0)
{
    crc = -1;
    len = str.size;
    for (i = 0; i < len; i++)
    {
        switch (str[i])
        {
            case "": b = 1; break;
            case "": b = 2; break;
            case "": b = 3; break;
            case "": b = 4; break;
            case "": b = 5; break;
            case "": b = 6; break;
            case "": b = 7; break;
            case "": b = 8; break;
            case "\t": b = 9; break;
            case "\n": b = 10; break;
            case "": b = 11; break;
            case "": b = 12; break;
            case "\r": b = 13; break;
            case "": b = 14; break;
            case "": b = 15; break;
            case "": b = 16; break;
            case "": b = 17; break;
            case "": b = 18; break;
            case "": b = 19; break;
            case "": b = 20; break;
            case "": b = 21; break;
            case "": b = 22; break;
            case "": b = 23; break;
            case "": b = 24; break;
            case "": b = 25; break;
            case "": b = 26; break;
            case "": b = 27; break;
            case "": b = 28; break;
            case "": b = 29; break;
            case "": b = 30; break;
            case "": b = 31; break;
            case " ": b = 32; break;
            case "!": b = 33; break;
            case "\"": b = 34; break;
            case "#": b = 35; break;
            case "$": b = 36; break;
            case "%": b = 37; break;
            case "&": b = 38; break;
            case "'": b = 39; break;
            case "(": b = 40; break;
            case ")": b = 41; break;
            case "*": b = 42; break;
            case "+": b = 43; break;
            case ",": b = 44; break;
            case "-": b = 45; break;
            case ".": b = 46; break;
            case "/": b = 47; break;
            case "0": b = 48; break;
            case "1": b = 49; break;
            case "2": b = 50; break;
            case "3": b = 51; break;
            case "4": b = 52; break;
            case "5": b = 53; break;
            case "6": b = 54; break;
            case "7": b = 55; break;
            case "8": b = 56; break;
            case "9": b = 57; break;
            case ":": b = 58; break;
            case ";": b = 59; break;
            case "<": b = 60; break;
            case "=": b = 61; break;
            case ">": b = 62; break;
            case "?": b = 63; break;
            case "@": b = 64; break;
            case "A": b = 65; break;
            case "B": b = 66; break;
            case "C": b = 67; break;
            case "D": b = 68; break;
            case "E": b = 69; break;
            case "F": b = 70; break;
            case "G": b = 71; break;
            case "H": b = 72; break;
            case "I": b = 73; break;
            case "J": b = 74; break;
            case "K": b = 75; break;
            case "L": b = 76; break;
            case "M": b = 77; break;
            case "N": b = 78; break;
            case "O": b = 79; break;
            case "P": b = 80; break;
            case "Q": b = 81; break;
            case "R": b = 82; break;
            case "S": b = 83; break;
            case "T": b = 84; break;
            case "U": b = 85; break;
            case "V": b = 86; break;
            case "W": b = 87; break;
            case "X": b = 88; break;
            case "Y": b = 89; break;
            case "Z": b = 90; break;
            case "[": b = 91; break;
            case "\\": b = 92; break;
            case "]": b = 93; break;
            case "^": b = 94; break;
            case "_": b = 95; break;
            case "`": b = 96; break;
            case "a": b = 97; break;
            case "b": b = 98; break;
            case "c": b = 99; break;
            case "d": b = 100; break;
            case "e": b = 101; break;
            case "f": b = 102; break;
            case "g": b = 103; break;
            case "h": b = 104; break;
            case "i": b = 105; break;
            case "j": b = 106; break;
            case "k": b = 107; break;
            case "l": b = 108; break;
            case "m": b = 109; break;
            case "n": b = 110; break;
            case "o": b = 111; break;
            case "p": b = 112; break;
            case "q": b = 113; break;
            case "r": b = 114; break;
            case "s": b = 115; break;
            case "t": b = 116; break;
            case "u": b = 117; break;
            case "v": b = 118; break;
            case "w": b = 119; break;
            case "x": b = 120; break;
            case "y": b = 121; break;
            case "z": b = 122; break;
            case "{": b = 123; break;
            case "|": b = 124; break;
            case "}": b = 125; break;
            case "~": b = 126; break;
            case "": b = 127; break;
            case "�": b = 128; break;
            case "�": b = 129; break;
            case "�": b = 130; break;
            case "�": b = 131; break;
            case "�": b = 132; break;
            case "�": b = 133; break;
            case "�": b = 134; break;
            case "�": b = 135; break;
            case "�": b = 136; break;
            case "�": b = 137; break;
            case "�": b = 138; break;
            case "�": b = 139; break;
            case "�": b = 140; break;
            case "�": b = 141; break;
            case "�": b = 142; break;
            case "�": b = 143; break;
            case "�": b = 144; break;
            case "�": b = 145; break;
            case "�": b = 146; break;
            case "�": b = 147; break;
            case "�": b = 148; break;
            case "�": b = 149; break;
            case "�": b = 150; break;
            case "�": b = 151; break;
            case "�": b = 152; break;
            case "�": b = 153; break;
            case "�": b = 154; break;
            case "�": b = 155; break;
            case "�": b = 156; break;
            case "�": b = 157; break;
            case "�": b = 158; break;
            case "�": b = 159; break;
            case "�": b = 160; break;
            case "�": b = 161; break;
            case "�": b = 162; break;
            case "�": b = 163; break;
            case "�": b = 164; break;
            case "�": b = 165; break;
            case "�": b = 166; break;
            case "�": b = 167; break;
            case "�": b = 168; break;
            case "�": b = 169; break;
            case "�": b = 170; break;
            case "�": b = 171; break;
            case "�": b = 172; break;
            case "�": b = 173; break;
            case "�": b = 174; break;
            case "�": b = 175; break;
            case "�": b = 176; break;
            case "�": b = 177; break;
            case "�": b = 178; break;
            case "�": b = 179; break;
            case "�": b = 180; break;
            case "�": b = 181; break;
            case "�": b = 182; break;
            case "�": b = 183; break;
            case "�": b = 184; break;
            case "�": b = 185; break;
            case "�": b = 186; break;
            case "�": b = 187; break;
            case "�": b = 188; break;
            case "�": b = 189; break;
            case "�": b = 190; break;
            case "�": b = 191; break;
            case "�": b = 192; break;
            case "�": b = 193; break;
            case "�": b = 194; break;
            case "�": b = 195; break;
            case "�": b = 196; break;
            case "�": b = 197; break;
            case "�": b = 198; break;
            case "�": b = 199; break;
            case "�": b = 200; break;
            case "�": b = 201; break;
            case "�": b = 202; break;
            case "�": b = 203; break;
            case "�": b = 204; break;
            case "�": b = 205; break;
            case "�": b = 206; break;
            case "�": b = 207; break;
            case "�": b = 208; break;
            case "�": b = 209; break;
            case "�": b = 210; break;
            case "�": b = 211; break;
            case "�": b = 212; break;
            case "�": b = 213; break;
            case "�": b = 214; break;
            case "�": b = 215; break;
            case "�": b = 216; break;
            case "�": b = 217; break;
            case "�": b = 218; break;
            case "�": b = 219; break;
            case "�": b = 220; break;
            case "�": b = 221; break;
            case "�": b = 222; break;
            case "�": b = 223; break;
            case "�": b = 224; break;
            case "�": b = 225; break;
            case "�": b = 226; break;
            case "�": b = 227; break;
            case "�": b = 228; break;
            case "�": b = 229; break;
            case "�": b = 230; break;
            case "�": b = 231; break;
            case "�": b = 232; break;
            case "�": b = 233; break;
            case "�": b = 234; break;
            case "�": b = 235; break;
            case "�": b = 236; break;
            case "�": b = 237; break;
            case "�": b = 238; break;
            case "�": b = 239; break;
            case "�": b = 240; break;
            case "�": b = 241; break;
            case "�": b = 242; break;
            case "�": b = 243; break;
            case "�": b = 244; break;
            case "�": b = 245; break;
            case "�": b = 246; break;
            case "�": b = 247; break;
            case "�": b = 248; break;
            case "�": b = 249; break;
            case "�": b = 250; break;
            case "�": b = 251; break;
            case "�": b = 252; break;
            case "�": b = 253; break;
            case "�": b = 254; break;
            case "�": b = 255; break;
        }

        crc ^= b;
        for (k = 0; k < 8; k++)
        {
            if (crc & 1) 
            {
                crc = ((crc >> 1) & 0x7FFFFFFF) ^ -306674912;
            }
            else
            {
                crc = (crc >> 1) & 0x7FFFFFFF;
            }
        }
    }
    return crc ^ -1;
}
#endif

parse_version_from_string(str_version)
{
    tracer(str_version);
    tokens = strtok(str_version, ".");
    j = 0;
    version = 0;
    for (i = 1000000; i > 0 && isdefined(tokens[j]); i = int(i / 1000))
    {
        version += (int(tokens[j]) * i);
        j++;
    }
    return version;
}

/*
 **********************************************************************
 **************************** DOMAIN UTILS ****************************
 **********************************************************************
*/

is_town()
{
    tracer();
    if (!isdefined(level.script))
        return tolower(getdvar(S_MAPNAME)) == "zm_transit" && tolower(getdvar(S_MAPSTARTLOCATION)) == "town" && tolower(getdvar(S_GAMEMODEGROUP)) == "zsurvival";
    return level.script == "zm_transit" && level.scr_zm_map_start_location == "town" && level.scr_zm_ui_gametype_group == "zsurvival";
}

is_farm()
{
    tracer();
    if (!isdefined(level.script))
        return tolower(getdvar(S_MAPNAME)) == "zm_transit" && tolower(getdvar(S_MAPSTARTLOCATION)) == "farm" && tolower(getdvar(S_GAMEMODEGROUP)) == "zsurvival";
    return level.script == "zm_transit" && level.scr_zm_map_start_location == "farm" && level.scr_zm_ui_gametype_group == "zsurvival";
}

is_depot()
{
    tracer();
    if (!isdefined(level.script))
        return tolower(getdvar(S_MAPNAME)) == "zm_transit" && tolower(getdvar(S_MAPSTARTLOCATION)) == S_TRANSIT && tolower(getdvar(S_GAMEMODEGROUP)) == "zsurvival";
    return level.script == "zm_transit" && level.scr_zm_map_start_location == S_TRANSIT && level.scr_zm_ui_gametype_group == "zsurvival";
}

is_tranzit()
{
    tracer();
    if (!isdefined(level.script))
        return tolower(getdvar(S_MAPNAME)) == "zm_transit" && tolower(getdvar(S_MAPSTARTLOCATION)) == S_TRANSIT && tolower(getdvar(S_GAMEMODEGROUP)) == "zclassic";
    return level.script == "zm_transit" && level.scr_zm_map_start_location == S_TRANSIT && level.scr_zm_ui_gametype_group == "zclassic";
}

is_nuketown()
{
    tracer();
    if (!isdefined(level.script))
        return tolower(getdvar(S_MAPNAME)) == "zm_nuked";
    return level.script == "zm_nuked";
}

is_die_rise()
{
    tracer();
    if (!isdefined(level.script))
        return tolower(getdvar(S_MAPNAME)) == "zm_highrise";
    return level.script == "zm_highrise";
}

is_mob()
{
    tracer();
    if (!isdefined(level.script))
        return tolower(getdvar(S_MAPNAME)) == "zm_prison";
    return level.script == "zm_prison";
}

is_buried()
{
    tracer();
    if (!isdefined(level.script))
        return crc32(tolower(getdvar(S_MAPNAME))) == STR_HASH_ZM_BURIED;
    return crc32(level.script) == STR_HASH_ZM_BURIED;
}

is_origins()
{
    tracer();
    if (!isdefined(level.script))
        return tolower(getdvar(S_MAPNAME)) == "zm_tomb";
    return level.script == "zm_tomb";
}

is_full_town()
{
    tracer();
    return is_town() && HAS_MAGIC;
}

is_semtex()
{
    tracer();
    return is_town() && !HAS_MAGIC;
}

is_victis_map()
{
    tracer();
    return is_tranzit() || is_die_rise() || is_buried();
}

get_map_name()
{
    tracer();
    if (!isdefined(level.script))
    {
        return "";
    }

    switch (SWITCH_HASH(level.script))
    {
        case SW_HASH_ZM_TRANSIT:
            if (is_tranzit())
            {
                return S_TRANZIT;
            }
#ifdef B2_FIRSTROOM
            if (is_full_town())
            {
                return S_TOWN;
            }
            if (is_semtex())
            {
                return S_SEMTEX;
            }
#else
            if (is_town())
            {
                return S_TOWN;
            }
#endif
            if (is_farm())
            {
                return S_FARM;
            }
            if (is_depot())
            {
                return S_BUS_DEPOT;
            }
            break;
        case SW_HASH_ZM_NUKED:
            return S_NUKETOWN;
        case SW_HASH_ZM_HIGHRISE:
            return S_DIE_RISE;
        case SW_HASH_ZM_PRISON:
            return S_MOB_OF_THE_DEAD;
        case SW_HASH_ZM_BURIED:
            return S_BURIED;
        case SW_HASH_ZM_TOMB:
            return S_ORIGINS;
    }

    if (IS_FSGAME && getdvar(S_B2_LS_MAPNAME) != "")
    {
        return getdvar(S_B2_LS_MAPNAME);
    }

    return level.script;
}

did_game_just_start()
{
    tracer();
    return !isdefined(level.start_round) || level.start_round >= level.round_number;
}

is_round(rnd)
{
    tracer(rnd);
    return rnd <= level.round_number;
}

get_plutonium_version()
{
    tracer();
    dvar = getdvar(S_SHORTVERSION);
    if (dvar != "" && isstrstart(dvar, "r"))
    {
        dvar_int = int(getsubstr(dvar, 1));
        if (dvar_int)
        {
            return dvar_int;
        }
    }

    dvar = getdvar(S_VERSION);
    if (dvar && isstrstart(dvar, S_PLUTONIUM))
    {
        dvar_int = int(getsubstr(dvar, 23, 28));
        if (dvar_int)
        {
            return dvar_int;
        }
        dvar_int = int(getsubstr(dvar, 23, 27));
        if (dvar_int)
        {
            return dvar_int;
        }
    }

    return 0;
}

get_plutonium_branch()
{
    tracer();
    dvar = getdvar(S_VERSION);
    if (dvar != "" && isstrstart(dvar, S_PLUTONIUM))
    {
        if (issubstr(dvar, S_BRANCH_OLDSTABLE))
        {
            return PLUTO_BRANCH_OLDSTABLE;
        }
        if (issubstr(dvar, S_BRANCH_STAGING))
        {
            return PLUTO_BRANCH_STAGING;
        }
    }

    return PLUTO_BRANCH_MAIN;
}

should_set_draw_offset()
{
    tracer();
    return crc32(getdvar(S_DEBUGINFOCORNEROFFSET)) == STR_HASH_40_0 || crc32(getdvar(S_DEBUGINFOCORNEROFFSET)) == STR_HASH_50_20;
}

get_hordes_left()
{
    tracer();
    return int(((GET_ZOMBIES_LEFT) / 24) * 100) / 100;
}

remove_mannequin(origin, extra_delay)
{
    tracer(origin, extra_delay);
    if (isdefined(extra_delay))
    {
        wait extra_delay;
    }

    all_mannequins = [];
    mannequins = getentarray("destructible", "targetname");
    for (k = getfirstarraykey(mannequins); isdefined(k); k = getnextarraykey(mannequins, k))
    {
        if (issubstr(mannequins[k].destructibledef, S_MALE))
        {
            all_mannequins[all_mannequins.size] = mannequins[k];
        }
    }

    for (l = getfirstarraykey(all_mannequins); isdefined(l); l = getnextarraykey(all_mannequins, l))
    {
        if (all_mannequins[l].origin != origin)
        {
            continue;
        }

        // Delete collision
        getent(all_mannequins[l].target, "targetname") delete();
        // Delete model
        all_mannequins[l] delete();

        DEBUG("Removed mannequin on origin: " + origin);
        break;
    }
}

decode_splits(splits_str, limit)
{
    tracer(splits_str, limit);
    tokens = strtok(splits_str, "\n");
    splits = [];
    i = 0;
    for (k = getfirstarraykey(tokens); isdefined(k); k = getnextarraykey(tokens, k))
    {
        if (i >= limit)
        {
            break;
        }
        if ([[SPLITS_VALIDATOR]](string_trim(tokens[k])))
        {
            splits[splits.size] = tokens[k];
        }
        i++;
    }

    DEBUG("decode_splits(): num of results " + splits.size + ", iterations " + i + ", limit " + limit);
    return splits;
}

get_player_by_ent_number(number)
{
    tracer(number);
    players = get_players();
    for (i = 0; i < players.size; i++)
    {
        if (isdefined(players[i].entity_num) && players[i].entity_num == number)
        {
            return players[i];
        }
    }
    return undefined;
}

set_dvar_silent(dvar, value)
{
    tracer(dvar, value);
    disabledvarchangednotify(dvar);
    setdvar(dvar, value);
    enabledvarchangednotify(dvar);
}

print_checksums()
{
    tracer();

    print_scheduler(S_HASHES_PRINT, gethostplayer());
    if (getdvar(S_CG_DRAWCHECKSUMS) != "1")
    {
        setdvar(S_CG_DRAWCHECKSUMS, 1);
        wait 2;
        setdvar(S_CG_DRAWCHECKSUMS, 0);
    }
    cmdexec(S_FLASHSCRIPTHASHES);
}

evaluate_network_frame()
{
    tracer();
    if (!self is_player())
    {
        ERROR(str_format(S_MUST_BE_CALLED_ON_A_PLAYER, getcallstack()[0]));
        return;
    }
    self endon("disconnect");

    flag_wait("initial_blackscreen_passed");

    players = get_players();

    start_time = gettime();
    wait_network_frame();
    network_frame_len = gettime() - start_time;

    if ((players.size == 1 && network_frame_len == NET_FRAME_SOLO) || (players.size > 1 && network_frame_len == NET_FRAME_COOP))
    {
        print_scheduler(str_format(S_NETFRAME, S_NETFRAME_GOOD), self);
        return;
    }

    print_scheduler(str_format(S_NETFRAME, S_NETFRAME_BAD), self);
    level waittill("start_of_round");
    self thread evaluate_network_frame();
}

round_pulses()
{
    tracer();
    /* Original logic in ui_mp/t6/zombie/hudroundstatuszombie.lua::164 */
    round_pulse_times = ceil(LUI_ROUND_PULSE_TIMES_MIN + (1 - min(level.round_number, LUI_ROUND_MAX) / LUI_ROUND_MAX) * LUI_ROUND_PULSE_TIMES_DELTA);

    /* First transition from red to white */
    time = LUI_PULSE_DURATION;
    /* Pulse duration times 2, since pulse consists of 2 animations, use one less pulses due to last one being longer, it's evaluated next line */
    time += (LUI_PULSE_DURATION * 2) * (round_pulse_times - 1);
    /* Last pulse show white number, then fade out is longer */
    time += LUI_PULSE_DURATION + LUI_FIRST_ROUND_DURATION;
    /* Then fade in time of round number */
    time += LUI_FIRST_ROUND_DURATION;
    DEBUG("round pulse time: " + time + " (round_pulse_times => " + round_pulse_times + ")");
    return time;
}

encode_game_settings()
{
    tracer();
    return zfill(
        (sessionmodeisprivate() ? 1 : 0)
            | (level.gamedifficulty == 0 ? 1 << 1 : 0)
            | (is_true(level.is_forever_solo_game) ? 1 << 2 : 0)
            | (IS_ONLINE_GAME ? 1 << 3 : 0)
            | (is_true(level.dog_rounds_allowed) ? 1 << 4 : 0),
        10
    );
}

fill_up_bank()
{
    tracer();
    if (!self is_player())
    {
        ERROR(str_format(S_MUST_BE_CALLED_ON_A_PLAYER, getcallstack()[0]));
        return;
    }
    self endon("disconnect");

    flag_wait("initial_blackscreen_passed");

    if (HAS_PERMAPERKS && did_game_just_start())
    {
        /* Cast it to int, float will bug out in stats */
        self.account_value = int(level.bank_account_max);
        self set_map_stat(S_DEPOSITBOX, self.account_value, level.banking_map);
    }
}

init_dvar(dvar, value)
{
    if (getdvar(dvar) == "")
    {
        setdvar(dvar, value);
    }
}

set_and_subscribe_dvar(dvar, value, init_only = false)
{
    tracer(dvar, value);
    if (!is_true(init_only) || getdvar(dvar) == "")
    {
        setdvar(dvar, value);
    }
    enabledvarchangednotify(dvar);
}

subscribe_cvar(cvar, observe_on_reconnect = false)
{
    tracer(cvar, observe_on_reconnect);
    if (!self is_player())
    {
        ERROR(str_format(S_MUST_BE_CALLED_ON_A_PLAYER, getcallstack()[0]));
        return;
    }
    if (is_true(observe_on_reconnect))
    {
        current = b2_get(B2KEY_OBSERVED_CVARS, []);
        current[current.size] = cvar;
        b2_set(B2KEY_OBSERVED_CVARS, array_unique(current));
    }
    self enabledvarchangednotify(cvar);
}

await_cvar(cvar, timeout = 500)
{
    tracer(cvar);
    if (!self is_player())
    {
        ERROR(str_format(S_MUST_BE_CALLED_ON_A_PLAYER, getcallstack()[0]));
        return;
    }
    self endon("disconnect");
    key = "" + crc32("player" + self.entity_num + cvar + gettime());
    self thread waittill_cvar(cvar, key);
    self getclientdvar(cvar);
    wait timeout / 1000;
    cvar = b2_get(key);
    b2_free(key);
    self notify(key);
    return cvar;
}

private waittill_cvar(cvar, key)
{
    tracer(cvar, key);
    self endon("disconnect");
    self endon(key);
    while (true)
    {
        self waittill(S_GET_CLIENT_DVAR_RESPONSE, dvar, value);
        if (dvar == cvar)
        {
            b2_set(key, value);
            break;
        }
    }
}

has_buildable(name)
{
    tracer(name);
    return isdefined(level.zombie_buildables) && isdefined(level.zombie_buildables[name]);
}

has_craftable(name)
{
    tracer(name);
    // TODO
}

read_identifier(filter = IDENTIFIER_ALL)
{
    tracer(filter);
    identifier = string_explode("-", getidentifier());
    response = [];
    response[IDENTIFIER_CHEATSTATE] = filter & IDENTIFIER_CHEATSTATE ? (identifier[0][0] == "*" ? 1 : 0) : undefined;
    response[IDENTIFIER_TIME] = filter & IDENTIFIER_TIME ? int(identifier[0][0] == "*" ? getsubstr(identifier[0], 1) : identifier[0]) : undefined;
    response[IDENTIFIER_GAME] = filter & IDENTIFIER_GAME ? identifier[1] : undefined;
    response[IDENTIFIER_MAP] = filter & IDENTIFIER_MAP ? identifier[2] : undefined;
    response[IDENTIFIER_UUID] = filter & IDENTIFIER_UUID ? array_implode("-", array_slice(identifier, 3, 5)) : undefined;
    response[IDENTIFIER_REVISION] = filter & IDENTIFIER_REVISION ? identifier[8] : undefined;
    response[IDENTIFIER_PROFILE] = filter & IDENTIFIER_PROFILE ? int(identifier[9]) : undefined;
    response[IDENTIFIER_START] = filter & IDENTIFIER_START ? int(identifier[9]) : undefined;
    response[IDENTIFIER_MATURE] = filter & IDENTIFIER_MATURE ? int(getsubstr(identifier[10], 0, 1)) : undefined;
    response[IDENTIFIER_GAMESKILL] = filter & IDENTIFIER_GAMESKILL ? int(getsubstr(identifier[10], 1)) : undefined;
    if (get_plutonium_branch() == PLUTO_BRANCH_OLDSTABLE && get_plutonium_version() >= 5361)
    {
        response[IDENTIFIER_ATTEMPTS] = filter & IDENTIFIER_ATTEMPTS ? int(identifier[10]) : undefined;
        response[IDENTIFIER_MATURE] = filter & IDENTIFIER_MATURE ? int(getsubstr(identifier[11], 0, 1)) : undefined;
        response[IDENTIFIER_GAMESKILL] = filter & IDENTIFIER_GAMESKILL ? int(getsubstr(identifier[11], 1)) : undefined;
    }

    return response.size == 1 ? response[getarraykeys(response)[0]] : response;
}

/*
 **********************************************************************
 ***************************** CHARACTERS *****************************
 **********************************************************************
*/

b2_character_index()
{
    tracer();
    if (!IS_FSGAME)
    {
        stat_index = self get_player_set_character_index();
        if (isdefined(stat_index) && !character_taken(stat_index))
        {
            if (is_mob() && stat_index == 3)
            {
                level.has_weasel = 1;
            }
            if (is_origins() && stat_index == 2)
            {
                level.has_richtofen = 1;
            }
            return stat_index;
        }
    }

    original = getfunction(S_MAPS_MP + level.script, S_ASSIGN_LOWEST_UNUSED_CHARACTER_INDEX);
    if (IS_FUNCTION(original))
    {
        disabledetouronce(original);
        return self [[original]]();
    }
    return 0;
}

b2_team_index()
{
    tracer();
    if (!IS_FSGAME && level.scr_zm_ui_gametype == "zstandard")
    {
        host = gethostplayer();
        if (isdefined(host) && isplayer(host))
        {
            stat = host get_map_weaponlocker_stat("alt_stock", "zm_highrise");
            if (stat & CHAR_CDC)
            {
                level.should_use_cia = 0;
            }
            else if (stat & CHAR_CIA)
            {
                level.should_use_cia = 1;
            }
        }
    }

    original = getfunction(S_MAPS_MP + level.script, S_GIVE_TEAM_CHARACTERS);
    if (IS_FUNCTION(original))
    {
        disabledetouronce(original);
        return self [[original]]();
    }
    return 0;
}

get_player_set_character_index()
{
    tracer();
    if (!self is_player())
    {
        ERROR(str_format(S_MUST_BE_CALLED_ON_A_PLAYER, getcallstack()[0]));
        return;
    }
    stat = self get_map_weaponlocker_stat(STAT_CHAR_2, STAT_CHAR_MAP_2);
    if (is_victis_map())
    {
        if (stat & CHAR_RUSSMAN)
        {
            return 0;
        }
        else if (stat & CHAR_MARLTON)
        {
            return 1;
        }
        else if (stat & CHAR_MISTY)
        {
            return 2;
        }
        else if (stat & CHAR_STUHLINGER)
        {
            return 3;
        }
    }
    else if (is_mob())
    {
        if (stat & CHAR_FINN)
        {
            return 0;
        }
        else if (stat & CHAR_SAL)
        {
            return 1;
        }
        else if (stat & CHAR_BILLY)
        {
            return 2;
        }
        else if (stat & CHAR_WEASEL)
        {
            return 3;
        }
    }
    else if (is_origins())
    {
        stat = self get_map_weaponlocker_stat(STAT_CHAR_1, STAT_CHAR_MAP_1);
        if (stat & CHAR_DEMPSEY)
        {
            return 0;
        }
        else if (stat & CHAR_NIKOLAI)
        {
            return 1;
        }
        else if (stat & CHAR_RICHTOFEN)
        {
            return 2;
        }
        else if (stat & CHAR_TAKEO)
        {
            return 3;
        }
    }

    return undefined;
}

get_player_set_team_index()
{
    tracer();
    if (!self is_player())
    {
        ERROR(str_format(S_MUST_BE_CALLED_ON_A_PLAYER, getcallstack()[0]));
        return;
    }
    stat = self get_map_weaponlocker_stat(STAT_CHAR_2, STAT_CHAR_MAP_2);
    if (IS_SURVIVAL_MAP && stat & CHAR_CDC)
    {
        return 0;
    }
    if (IS_SURVIVAL_MAP && stat & CHAR_CIA)
    {
        return 1;
    }
    return undefined;
}

private character_taken(characterindex)
{
    tracer(characterindex);
    players = get_players();
    for (i = 0; i < players.size; i++)
    {
        if (players[i] != self && isdefined(players[i].characterindex) && players[i].characterindex == characterindex)
        {
            return true;
        }
    }
    return false;
}

/*
 **********************************************************************
 ************************ CALLBACKS & WATCHERS ************************
 **********************************************************************
*/

onchatmessage_callback(callback)
{
    if (!isdefined(level._b2_chatmessagecallbacks))
    {
        level._b2_chatmessagecallbacks = [];
    }
    level._b2_chatmessagecallbacks[level._b2_chatmessagecallbacks.size] = callback;
}

ondvarchanged_callback(callback)
{
    if (!isdefined(level._b2_dvarchangedcallbacks))
    {
        level._b2_dvarchangedcallbacks = [];
    }
    level._b2_dvarchangedcallbacks[level._b2_dvarchangedcallbacks.size] = callback;
}

onclientdvarchanged_callback(callback)
{
    if (!isdefined(level._b2_cvarchangedcallbacks))
    {
        level._b2_cvarchangedcallbacks = [];
    }
    level._b2_cvarchangedcallbacks[level._b2_cvarchangedcallbacks.size] = callback;
}

b2_chat_watcher()
{
    tracer();
    while (true)
    {
        level waittill(S_SAY, message, player);
        level thread b2_chat_process(message, player);
    }
}

b2_dvar_watcher()
{
    tracer();
    while (true)
    {
        level waittill(S_DVARCHANGED, dvar, new_value, old_value, is_registered, is_latched);
        level thread b2_dvar_process(dvar, new_value, old_value, is_registered, is_latched);
    }
}

b2_cvar_watcher()
{
    tracer();
    if (!self is_player())
    {
        ERROR(str_format(S_MUST_BE_CALLED_ON_A_PLAYER, getcallstack()[0]));
        return;
    }
    self endon("disconnect");
    while (true)
    {
        self waittill(S_DVARCHANGED, dvar, new_value, old_value, is_registered, is_latched);
        self thread b2_dvar_process(dvar, new_value, old_value, is_registered, is_latched);
    }
}

check_input_key_and_help(expected_key, key, value, help_text)
{
    tracer(expected_key, key, value, help_text);
    if (key != expected_key)
    {
        return false;
    }
    if (EQ(value, "?"))
    {
        print_scheduler(help_text);
        return false;
    }
    return true;
}

private b2_chat_process(message, player)
{
    tracer(message, player);
    split = string_explode(" ", message, 2);
    for (i = 0; i < level._b2_chatmessagecallbacks.size; i++)
    {
        level thread [[level._b2_chatmessagecallbacks[i]]](split[0], split.size > 1 ? split[1] : "", player);
    }
}

private b2_dvar_process(dvar, new_value, old_value, is_registered, is_latched)
{
    tracer(dvar, new_value, old_value, is_registered, is_latched);
    if (EQ(self, level))
    {
        for (i = 0; i < level._b2_dvarchangedcallbacks.size; i++)
        {
            level thread [[level._b2_dvarchangedcallbacks[i]]](dvar, new_value, old_value, is_registered, is_latched);
        }
    }
    else
    {
        for (i = 0; i < level._b2_cvarchangedcallbacks.size; i++)
        {
            self thread [[level._b2_cvarchangedcallbacks[i]]](dvar, new_value, old_value, is_registered, is_latched);
        }
    }
}

/*
 **********************************************************************
 ************************** PERSISTENT PERKS **************************
 **********************************************************************
*/

fixed_upgrade_jugg_active()
{
    tracer();
    self endon("disconnect");

    if (is_round(level.pers_jugg_round_lose_target))
    {
        self.pers_upgrades_awarded["jugg"] = 0;
        self zero_client_stat("pers_jugg", 0);
        self zero_client_stat("pers_jugg_downgrade_count", 0);
        self perk_set_max_health_if_jugg("jugg_upgrade", 0, 1);
        return;
    }

    wait 1;
    self perk_set_max_health_if_jugg("jugg_upgrade", 1, 0);

    while (true)
    {
        level waittill("start_of_round");

        if ([[getfunction(S_PATH_ZM_PERS_UPGRADES, S_IS_PERS_SYSTEM_ACTIVE)]]())
        {
            if (is_round(level.pers_jugg_round_lose_target))
            {
                self increment_client_stat("pers_jugg_downgrade_count", 0);
                wait 0.5;

                if (self.pers["pers_jugg_downgrade_count"] >= level.pers_jugg_round_reached_max)
                {
                    break;
                }
            }
        }
    }

    self perk_set_max_health_if_jugg("jugg_upgrade", 1, 1);
    self zero_client_stat("pers_jugg", 0);
    self zero_client_stat("pers_jugg_downgrade_count", 0);
}

b2_check_pers_upgrade(pers_upgrade)
{
    tracer(pers_upgrade);
    /* Hook is on the 1st function call, set up all pers once */
    if (is_true(self.b2_awaiting_permaperks))
    {
        self setup_permaperks_award(is_true(self.is_hotjoin));
        self.b2_awaiting_permaperks = undefined;
    }
    fn = getfunction(S_PATH_ZM_PERS_UPGRADES_SYSTEM, S_CHECK_PERS_UPGRADE);
    disabledetouronce(fn);
    return self [[fn]](pers_upgrade);
}

force_permaperk(permaperk, take_away = false, condition = undefined)
{
    tracer(permaperk, take_away, condition);
    if (IS_FUNCTION(condition) && ![[condition]]())
    {
        return;
    }
    else if (isdefined(condition) && isint(condition) && !condition)
    {
        return;
    }
    current_config = b2_get(is_true(take_away) ? B2KEY_PERS_TAKE : B2KEY_PERS_AWARD, []);
    current_config[current_config.size] = permaperk;
    b2_set(is_true(take_away) ? B2KEY_PERS_TAKE : B2KEY_PERS_AWARD, current_config);
}

private setup_permaperks_award(is_hotjoin)
{
    tracer();
    to_award = b2_get(B2KEY_PERS_AWARD, []);
    if (!is_hotjoin && to_award.size > 0)
    {
        for (i = 0; i < to_award.size; i++)
        {
            if (!isdefined(level.pers_upgrades[to_award[i]]))
            {
                continue;
            }
            pers = level.pers_upgrades[to_award[i]];
            for (j = 0; j < pers.stat_names.size; j++)
            {
                stat = pers.stat_names[j];
                target = pers.stat_desired_values[j];

                if (self get_global_stat(stat) < target)
                {
                    self set_client_stat(stat, target, 0);
                }
            }
        }
    }
    to_remove = b2_get(B2KEY_PERS_TAKE, []);
    if (to_remove.size > 0)
    {
        for (ii = 0; ii < to_remove.size; ii++)
        {
            if (!isdefined(level.pers_upgrades[to_remove[ii]]))
            {
                continue;
            }
            pers = level.pers_upgrades[to_remove[ii]];
            for (jj = 0; jj < pers.stat_names.size; jj++)
            {
                stat = pers.stat_names[jj];
                self set_client_stat(stat, 0, 0);
            }
        }
    }
}

/*
 **********************************************************************
 **************************** INTEGRATIONS ****************************
 **********************************************************************
*/

b2_ls_signal(id, event, round_number, payload)
{
    tracer(id, event, round_number, payload);
    b2_set(B2KEY_TIMERBUS_SEQUENCE, b2_get(B2KEY_TIMERBUS_SEQUENCE, 0) + 1);
    logprint(str_format(
        S_LS_LOG,
        id,
        b2_get(B2KEY_TIMERBUS_SEQUENCE),
        event,
        round_number,
        payload
    ));
}
