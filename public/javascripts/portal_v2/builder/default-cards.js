$(document).on('PageUpdate', function(event) {
	if (event.detail.page !== 'portal_home') return;

	var startIndex;

	$('#cards-banner').sortable({
		items: '.card',

		start: function(event, ui) {
			startIndex = $('#cards-banner .card').index(ui.item);
		},

		update: function(event, ui) {
			var endIndex =  $('#cards-banner .card').index(ui.item);
			var fromIndex = BuilderUtils.getCardIndex(startIndex);
			var toIndex = BuilderUtils.getCardIndex(endIndex)


			moveArrayElement(CARDS, fromIndex, toIndex);
			sendToEditor({
				action: 'setSelectionProperty',
				property: 'cards',
				value: CARDS
			});
			var stringifiedCards = BuilderUtils.getStringifiedCards();
			var script = `
				<script data-ce-id="default-cards-script">
					CARDS = ${stringifiedCards};
				</script>
			`;
			sendToEditor({
				action: 'updateOrAppendHTML',
				ceId: 'default-cards-script',
				html: script
			});
		}
	});
});