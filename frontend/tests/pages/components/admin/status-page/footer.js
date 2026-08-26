import { property } from "ember-cli-page-object";

const footer =  {
	saveBtn: {
		scope: '.form-button--submit',
		disabled: property('disabled')
	},
	cancelBtn: {
		scope: '.form-button--reset'
	}
};

export {
	footer
}
