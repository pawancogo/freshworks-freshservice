import { clickable, create, isVisible, text, attribute } from 'ember-cli-page-object';
import FreddySimilarSuggestions from 'freshservice/tests/pages/components/module-tickets/freddy-similar-suggestions';

export default create({
    
    descriptionContainerExists  : isVisible('[data-test-id="ticket-details-description-wrapper"]'),
    conversationsExists         : isVisible('[data-test-id="ticket-conversation-cards--wrapper"]'),
    conversationActionsExists: isVisible('[data-test-id="conversation-actions-container"]'),
    emailNotificationFailureDescriptionBannerExists: isVisible('.email-notification-failed-alert'),
    emailDeliveryFailedBannerText: text('[data-test-id="email-delivery-failed-content"]'),
    goToDetailsTab: clickable('#tab_details'),
    freddySuggestionBanner: FreddySimilarSuggestions,
    clickRequestedItemEditBtn: clickable('[data-test-id = "req-item-edit-btn"]'),
    clickRequestedItemMoreBtn: clickable('.req-item-more-dropdown .ember-basic-dropdown-trigger'),
    requestedItemEditName: '.req-item-edit [data-test-id="req-item-name"]',
    viewMoreBtn: clickable('.view-more-toggle'),
    viewMoreText: text('.view-more-toggle'),
    createAndViewInsightBtn: { 
        scope: '[data-test-id="ticket-details-description-wrapper"] .article-insight-btn',
        createArticle: {
            scope: '.view-insight-btn',
            attribute: attribute('href')
        }
    }
});
