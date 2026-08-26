import Component from '@glimmer/component';

export default class ModulePrintComponent extends Component {
	constructor() {
		super(...arguments);
		// Need this to add white background to the entire page
		document.body.classList.add('ember-print-page');
		document.documentElement.classList.add('dew-light-theme'); 
		// Need this to remove unwanted space in print preview
		const fullPageContainer = document.getElementsByClassName('full-screen-div');
		if(fullPageContainer.length) fullPageContainer[0].style.margin = 0;
	}
}
