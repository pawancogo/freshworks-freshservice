// To check whether block text is 'rtl' or 'ltr' (right-to-left or left-to-right)
export default (blockText) => {
    //  'weakChars' containing Unicode character ranges that represent
    //  characters with weak directionality. These characters generally do not affect
    //  the overall text direction.
    let weakChars = '\u0000-\u0040\u005B-\u0060\u007B-\u00BF\u00D7\u00F7\u02B9-\u02FF\u2000-\u2BFF\u2010-\u2029\u202C\u202F-\u2BFF';
    //  'rtlChars' containing Unicode character ranges that represent
    //  characters with right-to-left (RTL) directionality. Text containing these
    //  characters is likely to be displayed right-to-left.
    let rtlChars = '\u0591-\u07FF\u200F\u202B\u202E\uFB1D-\uFDFD\uFE70-\uFEFC';
    //  This regex is used to determine if a text string begins with characters
    //  that include zero or more weak characters (typically neutral or left-to-right direction) 
    //  followed by at least one character with Right-to-Left (RTL) directionality. 
    //  If this pattern is found at the start of the string, it signifies an RTL text direction.
    let rtlDirCheck = new RegExp(`^[${weakChars}]*[${rtlChars}]`);
    return (rtlDirCheck.test(blockText)) ? 'rtl' : 'ltr';
};