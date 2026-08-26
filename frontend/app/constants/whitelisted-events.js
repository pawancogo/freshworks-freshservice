/**
 * Contains the list of all pubsub events. 
 * event name syntax: pageNameOrFeatureName-eventName--pubsubEvent
 * eg: ticketsList-refreshList--pubsubEvent
 */
const WHITELISTED_EVENTS = new Set([
  'ticketDetails-refreshConversations--pubsubEvent',
  'ticketDetails-refreshInventoryAndServices--pubsubEvent',
]);

export default WHITELISTED_EVENTS;