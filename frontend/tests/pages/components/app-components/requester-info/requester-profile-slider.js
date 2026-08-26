import {
	create,
	clickable,
	isVisible,
	collection,
	hasClass
} from 'ember-cli-page-object';

const requesterProfileSlider = '.requester-profile-slider';
const requesterProfileSliderCloseBtn = `${requesterProfileSlider} .ember-modal-close`;
const tabs = '.multitab-navbar [role="tab"]';
const documentTab = '#panel_documents';
const attachments = `${documentTab} .document-container section > button`;

export default create({
    isVisible: isVisible(requesterProfileSlider),
    close: clickable(requesterProfileSliderCloseBtn),
    tabs: collection(tabs, {
        isActive: hasClass('active'),
        click: clickable()
    }),
    attachments: collection(attachments, {
        click: clickable()
    })
});
