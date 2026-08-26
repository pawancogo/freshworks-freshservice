BuilderUtils = {
	renderDefaultCards: function() {
		var visibleCards = CARDS.filter(isCardVisible);
		var cardsSection = document.getElementById('cards-banner');
		cardsSection.innerHTML = BUILDER_TEMPLATES.cards({cards: visibleCards});
		cardsSection.className = cardsSection.className.replace(/banner-\d+/, 'banner-' + visibleCards.length);
;	},

	getCardProperties: function(element) {
		var imageUrl = element.querySelector('img').getAttribute('src');
		var title = element.querySelector('h3').textContent;
		var description = element.querySelector('p').textContent;
		var link = element.getAttribute('href');
		var translationPaths = {
			title: element.querySelector('h3').dataset.ceTranslation,
			description: element.querySelector('p').dataset.ceTranslation
		};
		var isCustom = element.getAttribute('data-ce-custom') === 'true';
		var index = $('#cards-banner .card').index(element); // index of a default card among visible siblings
		// Get the position of the card among all siblings
		index = this.getCardIndex(index);
	
		return {
			imageUrl: imageUrl,
			title: title,
			description: description,
			link: link,
			translationPaths,
			isCustom: isCustom,
			index: index
		}
	},

	getStringifiedCards: function(){

		if(Object.keys(newDesignerCardTranslations).length){
			sendToEditor({
				action: 'updateNewTranslations',
				newTranslations: newDesignerCardTranslations
			})
			
			//Resetting newDesignerCardTranslations
			newDesignerCardTranslations={}; 
			sendToEditor({
				action: 'updatePortalVariables',
				data:{
					newDesignerCardTranslations:{}
				}
			})
		}

		var clonedCards = JSON.parse(JSON.stringify(CARDS));

		clonedCards = clonedCards.map(card=>{
			card.title = '{{' + card.titleTranslationPath + '}}'
			card.content = '{{' + card.contentTranslationPath + '}}'
			return card;
		})
      
      var stringifiedCards = JSON.stringify(clonedCards);
      
      return stringifiedCards.replaceAll('"{{', 'customTranslate("').replaceAll('}}"', '")');
	},

	getCards: function() {
		var isCardsDataUnchanged = this.isDeepEqual(initialCardsArray, CARDS);
		if (isCardsDataUnchanged) {
			return ALL_CARDS;
		} else {
			return CARDS;
		}
	},

	/**
	 * Returns the position of the card among all cards.
	 *
	 * @param {number} index The position of the card among the visible cards
	 */
	getCardIndex: function(index) {
		const card = CARDS.filter(isCardVisible)[index];
		return CARDS.indexOf(card);
	},

	isDeepEqual: function(object1, object2) {
		const objKeys1 = Object.keys(object1);
		const objKeys2 = Object.keys(object2);
	
		if (objKeys1.length !== objKeys2.length) return false;
	
		for (var key of objKeys1) {
			const value1 = object1[key];
			const value2 = object2[key];
	
			const isObjects = this.isObject(value1) && this.isObject(value2);
	
			if ((isObjects && !this.isDeepEqual(value1, value2)) ||
				(!isObjects && value1 !== value2)
			) {
				return false;
			}
		}
		return true;
	},
	
	isObject: function(object) {
		return object != null && typeof object === "object";
	},

	syncCustomCardTranslations: function(){
		/**
		 * Storing all the new card translation (i.e our generated translation path and respective value) in  global variable newDesignerCardTranslations.
		 * This translations in newDesignerCardTranslations will get updated only when user performs some operation in default card section say renaming title or rearraging the cards otherwise this won't be updated in unsaved changes so the user will not have any confusion
		 */
		

		CARDS.forEach(function(card){
			if(!card.titleTranslationPath){
				card["titleTranslationPath"] = "portal.card_title_"+uuid();
				newDesignerCardTranslations[card["titleTranslationPath"]] = card.title
			}

			if(!card.contentTranslationPath){
				card["contentTranslationPath"] = "portal.card_desc_"+uuid();
				newDesignerCardTranslations[card["contentTranslationPath"]] = card.content
			}
		})

		if(Object.keys(newDesignerCardTranslations).length){
			sendToEditor({
				action: 'updatePortalVariables',
				data:{
					newDesignerCardTranslations
				}
			})
			this.renderDefaultCards();
		} 
	}
};