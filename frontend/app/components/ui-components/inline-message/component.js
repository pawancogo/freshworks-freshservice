import Component from '@glimmer/component';

const inlineMessagesType = {
	"info": { icon: "circle-info"},
	"error": { icon: "circle-error"},
	"warning": { icon : "circle-warning"},
}
export default class UiComponentsInlineMessageComponent extends Component {

	get icon() {
		if (this.args.type) return inlineMessagesType[this.args.type].icon;
		return this.args.icon;
	}
}
