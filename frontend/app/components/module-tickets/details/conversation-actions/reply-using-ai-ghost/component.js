import Component from '@glimmer/component';

export default class ModuleTicketsDetailsConversationActionsReplyUsingAiGhostComponent extends Component {
	/** Translation: All translation keys for this component, stored elsewhere for readability */
	tKeyBase = 'fs.freddy_editor_copilot.reply_using_ai';
	tKeys = {
		ghostReplyText: `${this.tKeyBase}.ghost_reply_text`,
		ghostReplyTab: `${this.tKeyBase}.ghost_reply_tab`,
	};

  onClick = this.args.onClick || (() => {});
}
