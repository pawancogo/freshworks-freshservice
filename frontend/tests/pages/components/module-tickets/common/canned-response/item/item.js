import {attribute, clickable, collection, create, isVisible, text} from "ember-cli-page-object";
import { find } from "@ember/test-helpers";

export default create({
		scope: '[data-test-id="folder-canned-items"]',
		folderCannedItems: collection('[data-test-id="canned-item"]', {
				title: text('[data-test-id="item-title"]'),
				workspaceText: text('[data-test-id="item-workspace"]'),
				isWorkspaceVisible: isVisible('[data-test-id="item-workspace"]'),
				addBtnVisible: isVisible('[data-test-id="add-item-btn"]'),
				clickAddButton: clickable('[data-test-id="add-item-btn"]'),
				clickItem: clickable('[data-test-id="item-title"]'),
				isDescriptionRichBodyVisible: isVisible('[data-test-id="description-rich-body"]'),
				findDescriptionRichBody: () => find('[data-test-id="description-rich-body"]').innerHTML.trim(),
				isAttachmentVisible: isVisible('[data-test-id="attached-file"]'),
				isHeaderAlertVisible: isVisible('[data-test-id="header-alert"]'),
				getHeaderAlertAriaLabel: attribute('aria-label', '[data-test-id="header-alert"]')
		}),
});
