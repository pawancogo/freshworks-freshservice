import Controller from '@ember/controller';

export default class TicketsShowController extends Controller {
    queryParams =  ['current_tab', 'editor', 'focus_conversation', 'open_feedback', 'highlight', 'source_page', 'topic', 'scroll_to_section', 'similar_tickets_tab'];
}
