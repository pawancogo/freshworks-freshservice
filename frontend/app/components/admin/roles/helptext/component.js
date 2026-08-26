import Component from '@glimmer/component';

export default class HelptextComponent extends Component {
	learnMoreLink = window.Kbase.fetchLink('roles', ['learnmore']);
}
