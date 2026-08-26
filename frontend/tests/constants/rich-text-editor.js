const LIGHT_THEME_CONTENT = `
<div style="height:100px;color: red;background-color: WHITE;white-space:nowrap;">Color Name</div>
<div style="color:#111;background:rgb(255,255,255);">Combination of Color Styles</div>
<div style="font-size:14px;border:1px solid rgb(50%,50%,50%);">Border Color</div>
<div style="color:rgba(0,0,0,0.5);background:#FFFFFF80;">Transparent Color</div>
<div style="color: #751618;border:1px solid #F89EA0;">Normal Hex Color - Editor Colors</div>
`.trim().replaceAll('\n', '');

const LIGHT_THEME_CONTENT_IN_HEX = `
<div style="height:100px;color: #FF0000;background-color: #FFFFFF;white-space:nowrap;">Color Name</div>
<div style="color:#111111;background:#FFFFFF;">Combination of Color Styles</div>
<div style="font-size:14px;border:1px solid #808080;">Border Color</div>
<div style="color:#00000080;background:#FFFFFF80;">Transparent Color</div>
<div style="color: #751618;border:1px solid #F89EA0;">Normal Hex Color - Editor Colors</div>
`.trim().replaceAll('\n', '');


const EXPECTED_DARK_THEME_CONTENT = `
<div style="height:100px;color: #E00000;background-color: #000000;white-space:nowrap;">Color Name</div>
<div style="color:#F0F0F0;background:#000000;">Combination of Color Styles</div>
<div style="font-size:14px;border:1px solid #6E6E6E;">Border Color</div>
<div style="color:#FFFFFF80;background:#00000080;">Transparent Color</div>
<div style="color: #FFC2CB;border:1px solid #891C1E;">Normal Hex Color - Editor Colors</div>
`.trim().replaceAll('\n', '');

const LIGHT_THEME_CONTENT_SHORT = `<div style="background:#FFA500;">Short content</div>`;

const EXPECTED_DARK_THEME_CONTENT_SHORT = `<div style="background:#563400;">Short content</div>`;

export {
	LIGHT_THEME_CONTENT,
	LIGHT_THEME_CONTENT_IN_HEX,
	EXPECTED_DARK_THEME_CONTENT,
	LIGHT_THEME_CONTENT_SHORT,
	EXPECTED_DARK_THEME_CONTENT_SHORT
}
