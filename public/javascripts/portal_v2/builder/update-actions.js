(function() {
	builderUpdateActions = {
		update: function(data) {
			$(`[data-ce-id="${data.ceId}"]`).html(data.html);
		},
	
		updateText: function(data) {
			var targetElement = getTargetElement({
				ceId: data.ceId,
				childSelector: data.childSelector
			});
			targetElement.textContent = data.text;
		},
	
		updateAttribute: function(data) {
			var targetElement = getTargetElement({
				ceId: data.ceId,
				childSelector: data.childSelector
			});
			targetElement.setAttribute(data.attribute, data.value);
		},
	
		updateTextWithClass: function(data) {
			$("." + data.className).text(data.text);
		},
	
		updateAttributeWithClass: function(data) {
			$("." + data.className).attr(data.attrName, data.attrValue);
		},
	
		updateClassList: function(data) {
			$("." + data.className)[0].classList.add(data.value);
		},
	
		removeClassList: function(data) {
			$("." + data.className)[0].classList.remove(data.value);
		},
	
		replaceClassAttributeValue: function(data) {
			document.querySelector('[data-ce-id="' + data.ceId + '"]').classList.replace(data.oldvalue, data.newvalue);
		},
	
		styleUpdate: function(data) {
			var oldValue = parseInt($(`[data-ce-id="${data.ceId}"]`).css(data.propertyName).split('px')[0]);
			var newValue = parseInt(data.value.split('px')[0]);
			var propertyName = data.propertyName.split('margin-')[1];
			$(`[data-ce-id="${data.ceId}"]`).css(data.propertyName, data.value);
			var customEditor = document.getElementsByTagName('custom-editor')[0];
			var textWidget = document.getElementsByClassName("active-text-widget")[0];
			var deleteWidget = textWidget && textWidget.lastChild;
			if(customEditor && deleteWidget && propertyName == 'top'){
				var editorTop = parseInt($(customEditor)[0].style.top.split('px')[0]);
				var topValue = (editorTop - oldValue) + newValue + 'px';
				$(customEditor).css(propertyName, topValue);
				$(deleteWidget).css(propertyName, topValue);
			}
		},
	
		resetInlineStyle: function(data) {
			$(`[data-ce-id="${data.ceId}"]`).removeAttr("style");
		},
	
		placeholderUpdate: function(data) {
			window.currentEditor.selection.save();
			window.currentEditor.selection.restore();
			window.currentEditor.html.insert(window.designerFroalaInstance.insertPlaceholder(data.placeholder)); 
			window.currentEditor.events.trigger('contentChanged', [], true) //?triggering contentChanged event so placeholder update will be updated in sidebar
		},
	
		selectSection: function(data) {
			if(window.designerFroalaInstance){ //* Handling for text-editor
				$('.transparent-overlay').css('display', 'none');
				window.designerFroalaInstance.destoryCurrentEditor(); 
			}
			var section = $("[data-ce-id='" + data.ceId + "']").closest("[data-ce-type='section']");
			selectElement(section);
		},
	
		cloneSection: function(data) {
			var section = $("[data-ce-id='" + data.originalSectionCeId + "']").closest("[data-ce-type='section']");
			var clonedSectionHTMLString = Handlebars.compile(data.clonedSection)();
			var clonedSection = section.after(clonedSectionHTMLString)[0].nextElementSibling
			appendSectionEditorOptions(clonedSection);
			clonedSection.click();
			scrollToElement(clonedSection);
		},

		deleteCard: function(data) {			
			CARDS.splice(data.index, 1);
			BuilderUtils.renderDefaultCards();
		},
	
		toggleCard: function(data) {			
			var card = CARDS[data.index];
			card.isHidden = !card.isHidden; 
			BuilderUtils.renderDefaultCards();
		},
			
		updateCardProperty: function(data) {			
			var card = CARDS[data.index];
			var property = data.property;
			var value = data.value;
			card[property] = value;
		},

		updateCustomTranslations: function(data){
			I18n.custom_translations = data.customTranslations;
		},

		updateDesignerCardTranslations: function(data){
			newDesignerCardTranslations = data.newDesignerCardTranslations;
		}
	};
	
	function getTargetElement(targetElementData) {
		var ceId = targetElementData.ceId;
		var childSelector = targetElementData.childSelector;
	
		if (childSelector) {
			var targetParent = document.querySelector('[data-ce-id="' + ceId + '"]') || selectedElement;
			return targetParent.querySelector(childSelector);
		}
	
		return document.querySelector('[data-ce-id="' + ceId + '"]') || selectedElement;
	}
})();