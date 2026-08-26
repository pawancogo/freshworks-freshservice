import Component from '@glimmer/component';
import { action } from '@ember/object';

export default class TestPeriodAlertComponent extends Component {
	APP_ICONS = Object.freeze({ slack: 'slack', msteams: 'ms-teams', gchat: 'google-chat' });

	/** Translations */
	get tKeyBase() {
		return this.appName === 'gchat'
			? 'fs.gchat.controlled_rollout.channel'
			: 'fs.servicebot.controlled_rollout.channel';
	}
	get titleKey() {
		return `${this.tKeyBase}.title`;
	}
	get createChannelKey() {
		const suffix = this.appName === 'gchat' ? 'create_space' : 'create_channel';
		return `${this.tKeyBase}.${suffix}`;
	}

	/** Inputs */
	appName = this.args.appName || null;
	channelName = this.args.channelName || null;
	channelId = this.args.channelId || null;
	workspaceName = this.args.workspaceName || null;
	tenantId = this.args.tenantId || null;

	/** Return corresponding svg icon name for slack/msteams */
	get appIcon() {
		return this.APP_ICONS[this.appName] || '';
	}

	/** All the inputs needed for forming a slack/teams link are present (G Chat is never opened as an external link here) */
	get isChannelLinkable() {
		return (
			(this.appName === 'slack' && this.workspaceName && this.channelId) ||
			(this.appName === 'msteams' &&
				this.channelName &&
				this.channelId &&
				this.tenantId)
		);
	}

	/** Link to slack / msteams if necessary input args present; else do nothing (button won't be linkable) */
	@action
	linkToApp() {
		if (this.isChannelLinkable) {
			this.appName === 'slack' &&
				this.linkToSlackChannel(this.workspaceName, this.channelId);
			this.appName === 'msteams' &&
				this.linkToMSTeams(this.channelName, this.channelId, this.tenantId);
		}
	}

	/** UTIL: Formulate link to Slack channel page in new tab */
	linkToSlackChannel(workspaceName, channelId) {
		if (workspaceName && channelId) {
			const slackUrl = `https://${workspaceName}.slack.com/archives/${channelId}`;
			window.open(slackUrl, '_blank');
		}
	}

	/** UTIL: Formulate link to MS Teams page in new tab */
	linkToMSTeams(channelName, channelId, tenantId) {
		if (channelName && channelId && tenantId) {
			const msteamsUrl = `https://teams.microsoft.com/l/channel/${channelName}/${channelId}?tenantId=${tenantId}`;
			window.open(msteamsUrl, '_blank');
		}
	}
}
