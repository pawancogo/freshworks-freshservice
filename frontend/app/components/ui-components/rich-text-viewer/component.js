import Component from '@glimmer/component';
import { inject as service } from '@ember/service';

export default class UiComponentsRichTextViewerComponent extends Component {
	@service currentTheme;

	get contentAlreadyThemed(){
		return this.args.contentAlreadyThemed || false;
	}

	get themedContent() {
		return this.contentAlreadyThemed ? this.args.content : this.currentTheme.getThemedContent(this.args.content);
	}
}
