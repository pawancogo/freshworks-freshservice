import { create, isVisible, count, text, collection, attribute } from 'ember-cli-page-object';
  
const SELECTORS = {
	'PROPERTIES': '[data-test-id="properties-section"]',
	'REQUESTED_ITEMS': '[data-test-id="requested-items-section"]',
	'DESCRIPTION': '[data-test-id="description-section"]',
	'ASSETS': '[data-test-id="assets-section"]',
	'CMDB': '[data-test-id="cmdb-items-section"]',
	'APPROVALS': '[data-test-id="approvals-section"]',
	'EOB_DETAILS' : '[data-test-id="eob-details-section"]',
	'EOF_DETAILS': '[data-test-id="eof-details-section"]',
	'COMMENTS': '[data-test-id="comments-section"]',
	'HEADER': '[data-test-id="header-section"]',
	'RESOLUTION_NOTE': '[data-test-id="resolution-note-section"]',
	'RESPONDER': '[data-test-id="responder_id"] span',

	requestedItems: {
		item: '[data-test-id="requested-items-section"] .req-item',
		title: '[data-test-id="requested-item-title"]',
		fields: '#req-item-fields',

		rte: {
			customRichText1: {
				scope: '[data-test-id="custom_rich_text_1"]',
				strong: 'strong',
				em: 'em',
				listItem: 'ul li',
				link: 'a',
			},
			fields: '> [data-test-id^="custom_rich_text_"]',
			inlineImage: '[data-test-id="custom_rich_text_3"] img[alt="Inline test image"]',
			section: '[data-test-id="section_rte"]',
			bundle: '[data-test-id="bundle_rte"]',
			shared: '[data-test-id="shared_rte"]',
		},

		attachment: {
			parent: '[data-test-id="attachment_outside"] .cf-value span',
			section: '[data-test-id="section_attachment"] .cf-value span',
			bundle: '[data-test-id="bundle_attachment"] .cf-value span',
			shared: '[data-test-id="shared_attachment"] .cf-value span',
		},

		formula: {
			fullName: '[data-test-id="formula_full_name"] .cf-value',
			totalCost: '[data-test-id="formula_total_cost"] .cf-value',
			sectionTotalCost: '[data-test-id="section_formula_total_cost"] .cf-value',
			sharedTotalCost: '[data-test-id="shared_formula_total_cost"] .cf-value',
		}
	}

}
  
export default create({
	ticket:{
		isPropertiesShown: isVisible(SELECTORS.PROPERTIES),
		isRequestedItemsShown: isVisible(SELECTORS.REQUESTED_ITEMS),
		isDescriptionShown: isVisible(SELECTORS.DESCRIPTION),
		isAssetsShown: isVisible(SELECTORS.ASSETS),
		isCmdbShown: isVisible(SELECTORS.CMDB),
		isApprovalsShown: isVisible(SELECTORS.APPROVALS),
		isEobDetailsShown: isVisible(SELECTORS.EOB_DETAILS),
		isEofDetailsShown: isVisible(SELECTORS.EOF_DETAILS),
		isCommentsShown: isVisible(SELECTORS.COMMENTS),
		isHeaderShown: isVisible(SELECTORS.HEADER),
		isResolutionNoteShown: isVisible(SELECTORS.RESOLUTION_NOTE),
		isHeaderTicketStatusShown: isVisible('[data-test-id="ticket-status"]'),
		isEofAssetFieldsShown: isVisible('[data-test-id="eof-details-section"] #asset-info.additional-info'),
		isEofSoftwareFieldsShown: isVisible('[data-test-id="eof-details-section"] #software-info.additional-info'),
		peerRespondedStatusCount: count('[data-test-id="peer-responded-status"]'),
		requestedCancelledApprovalCount: count('[data-test-id="requested-cancelled-status"]'),
		delegatedApprovalCount: count('[data-test-id="delegation-status"]'),
		priorityField: isVisible('[data-test-id="properties-section"] [data-test-id="priority"]'),
		urgencyField: isVisible('[data-test-id="properties-section"] [data-test-id="urgency"]'),
		tkpPropertiesItemField: isVisible('[data-test-id="properties-section"] [data-test-id="item"]'),
		reqItemDependentItemField: isVisible('#req-item-fields [data-test-id="cd_01_item"]'),
		reqItemSectionField: isVisible('#req-item-fields [data-test-id="section_text"]'),
		miTypeField: isVisible('[data-test-id="properties-section"] [data-test-id="customFields.major_incident_type"]'),
		miBusinessImpaceField: isVisible('[data-test-id="properties-section"] [data-test-id="customFields.business_impact"]'),
		miImpactedLocationsField: isVisible('[data-test-id="properties-section"] [data-test-id="customFields.impacted_locations"]'),
		miNoOfCustomersImpactedField: isVisible('[data-test-id="properties-section"] [data-test-id="customFields.no_of_customers_impacted"]'),
		conversationCount: count('[data-test-id="comments-section"] .conversation'),
		responderFieldText: text(SELECTORS.RESPONDER),

		requestedItems: collection(SELECTORS.requestedItems.item, {
			title: text(SELECTORS.requestedItems.title),
			fields: {
				scope: SELECTORS.requestedItems.fields,

				rte: {
					all: collection(SELECTORS.requestedItems.rte.fields, {
						testId: attribute('data-test-id'),
					}),

					customRichText1: {
						scope: SELECTORS.requestedItems.rte.customRichText1.scope,
						isStrongTagShown: count(SELECTORS.requestedItems.rte.customRichText1.strong),
						isEmTagShown: count(SELECTORS.requestedItems.rte.customRichText1.em),
						isListItemTagShown: count(SELECTORS.requestedItems.rte.customRichText1.listItem),
						isLinkTagShown: count(SELECTORS.requestedItems.rte.customRichText1.link),
					},
					isInlineImageTagShown: count(SELECTORS.requestedItems.rte.inlineImage),
					isSectionShown: isVisible(SELECTORS.requestedItems.rte.section),
					isBundleShown: isVisible(SELECTORS.requestedItems.rte.bundle),
					isSharedShown: isVisible(SELECTORS.requestedItems.rte.shared),
				},

				attachments: {
					parentFileNames: collection(SELECTORS.requestedItems.attachment.parent, { name: text() }),
					sectionFileNames: collection(SELECTORS.requestedItems.attachment.section, { name: text() }),
					bundleFileNames: collection(SELECTORS.requestedItems.attachment.bundle, { name: text() }),
					sharedFileNames: collection(SELECTORS.requestedItems.attachment.shared, { name: text() }),
				},

				formula: {
					fullNameValue: text(SELECTORS.requestedItems.formula.fullName),
					totalCostValue: text(SELECTORS.requestedItems.formula.totalCost),
					isSectionTotalCostShown: isVisible(SELECTORS.requestedItems.formula.sectionTotalCost),
					isSharedTotalCostShown: isVisible(SELECTORS.requestedItems.formula.sharedTotalCost),
					isBundleTotalCostShown: isVisible(SELECTORS.requestedItems.formula.totalCost),
				}
			},
		}),

		requestedItemByTitle(title) {
			return this.requestedItems.toArray().find((item) => item?.title?.trim() === title);
		},
	},
	change:{
		isPropertiesShown: isVisible(SELECTORS.PROPERTIES),
		isRequestedItemsShown: isVisible(SELECTORS.REQUESTED_ITEMS),
		isDescriptionShown: isVisible(SELECTORS.DESCRIPTION),
		isAssetsShown: isVisible(SELECTORS.ASSETS),
        isCmdbShown: isVisible(SELECTORS.CMDB),
		isApprovalsShown: isVisible(SELECTORS.APPROVALS),
		isEobDetailsShown: isVisible(SELECTORS.EOB_DETAILS),
		isEofDetailsShown: isVisible(SELECTORS.EOF_DETAILS),
		isCommentsShown: isVisible(SELECTORS.COMMENTS),
		isHeaderShown: isVisible(SELECTORS.HEADER),
		isHeaderTicketStatusShown: isVisible('[data-test-id="ticket-status"]'),
		peerRespondedStatusCount: count('[data-test-id="peer-responded-status"]'),
		isPlanningFieldsShown: isVisible('[data-test-id="planning-fields-section"]'),
		isReleaseInfoShown: isVisible('[data-test-id="release-info-section"]'),
		changeTypeField: isVisible('[data-test-id="properties-section"] [data-test-id="change_type"]'),
		categoryField: isVisible('[data-test-id="properties-section"] [data-test-id="category"]')
	}
});
