import { FROALA_TOOLBAR_OPTIONS_ALL } from 'freshservice/constants/froala-editor/all';

const EDITOR_SELECTOR = '.fr-translation-editor';

const FROALA_TOOLBAR_OPTIONS_CUSTOM_TRANSLATIONS = {
	fieldOptions: {
		...FROALA_TOOLBAR_OPTIONS_ALL.fieldOptions,
		...{
			richText: true,
			autofocus: true,
			renderInPlace: true,
			placeholderText: '',
			height: 80,
			tabSpaces: false,
			hasCustomButtons:true,
			customButtonsArray:[
				{name:'placeholder_modal'}
			],
			toolbarButtons : [
                'bold', 'italic', 'underline', 'fontSize',
                'textColor', 'backgroundColor','alignLeft', 'alignCenter', 'alignRight', 'alignJustify', 'insertLink', 'clearFormatting','placeholder_modal'
			],
			linkEditButtons: ['linkOpen', 'linkEdit'],
			linkAutoPrefix: 'https://',
			enter: 2,
			pastePlain: true,
			fontSize: Array(72).fill().map((_, i) => i+1),
			colorsHEXInput: true,
			forcedLightTheme: true,
			events: {
				blur : function () {
					document.querySelector(EDITOR_SELECTOR).classList.remove('focus');
				},
				focus: function () {
					document.querySelector(EDITOR_SELECTOR).classList.add('focus');
				},
				"commands.before": function(cmd, param){
					if(cmd==='fontSize'){
						let computedSize = Number(param.slice(0,-2))/16; //Slicing last 2 chars as param will contain value in px (say 14px) //By default 1 rem = 16px
						this.fontSize.apply(`clamp(14px, ${computedSize}rem, 4.5rem)`); //min-value->14px, max-value -> 72/16 (max-fontsize allowed in froala editor/1rem)
						return false;
					}
				}
			}
		}
	}
};

export {
	FROALA_TOOLBAR_OPTIONS_CUSTOM_TRANSLATIONS
}
