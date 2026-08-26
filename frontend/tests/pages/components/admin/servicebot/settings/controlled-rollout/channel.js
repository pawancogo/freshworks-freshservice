import { clickable, create, isVisible, text } from 'ember-cli-page-object';

export default create({
	heading: {
		scope: '.testperiod-channel-title',
		text: text(),
	},
	channelLinkButton: {
		scope: '.testperiod-channel-button',
		click: clickable(),
	},
  createButton: {
    scope: '.testperiod-channel-create',
    visible: isVisible(),
    click: clickable()
  },
	channelName: {
		scope: '.testperiod-channel-name',
		text: text(),
	},
});
