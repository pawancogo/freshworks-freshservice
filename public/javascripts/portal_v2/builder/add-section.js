var sectionHoverOptionsHandler={
	onMoveSectionUpClick: function(currentSection){
		var previousSection = $(currentSection).prevAll('[data-ce-type="section"]:first')[0];
		currentSection.parentElement.insertBefore(currentSection, previousSection);

		sendToEditor({
			action: 'moveSection',
			ceData:{id: $(currentSection).data('ce-id')},
			movement: 'up'
		});

		currentSection.click();
		scrollToElement(currentSection);
	},
	onMoveSectionDownClick: function(currentSection){
		var nextSection = $(currentSection).nextAll('[data-ce-type="section"]:first')[0];
		currentSection.parentElement.insertBefore(nextSection, currentSection);

		sendToEditor({
			action: 'moveSection',
			ceData:{id: $(currentSection).data('ce-id')},
			movement: 'down'
		});

		currentSection.click();
		scrollToElement(currentSection);
		
	},
	onCloneSectionClick: function(currentSection){
		sendToEditor({
			action: 'cloneSection',
			ceData:{id: $(currentSection).data('ce-id')}
		});
	},
	onDeleteSectionClick: function(currentSection){
		var ceId=$(currentSection).data('ce-id');
		var nextSection = $(currentSection).nextAll('[data-ce-type="section"]:first')[0];
		currentSection.remove();

		sendToEditor({
			action: 'removeNode',
			ceData:{id: ceId}
		});

		nextSection.click();
		scrollToElement(nextSection);
	}
}
function appendSectionEditorOptions(element){
	appendHoverOptions(element);

	if (element.dataset.ceSubtype !== 'custom') return;

	if (!element.querySelectorAll('.custom-section-column').length) {
		element.querySelector('.custom-section-content').innerHTML = BUILDER_TEMPLATES['partials/column-count-select']();
		return;
	}

	element.querySelectorAll('.custom-section-column').forEach(function(element) {
		if (!element.innerHTML.trim())
		element.innerHTML = BUILDER_TEMPLATES['partials/drag-and-drop-placeholder']();
	});

	element.querySelectorAll('[data-widget-name]').forEach(function(element){
		if($(element).data('ce-type') !== 'text')
			$(element).append($(BUILDER_TEMPLATES['widgets/delete_widget']()));
	});

}

function appendHoverOptions(element){
	var ceId=element.dataset.ceId;
    if(['hero-banner', 'home-lists-container'].includes(ceId)) return;
	$(element).prepend(BUILDER_TEMPLATES.section_hover_options());
}

function onHoverOptionClick(event){
	event.stopPropagation(); //* As this is progating to its parent section which could cause issue when that section is deleted using the hover option.
	var targetHandler = event.target.dataset.ceHoverOptionId;
	var currentSection = event.currentTarget.closest('[data-ce-type=section]');
	$('.add-section').remove();
	sectionHoverOptionsHandler[`on${targetHandler}Click`](currentSection);
}

function appendAddSection(targetElement){
	if((targetElement.nextElementSibling && targetElement.nextElementSibling.id==='add-section-bottom') || (targetElement.previousElementSibling && targetElement.previousElementSibling.id==='add-section-top')){
		return;
	}

	if(targetElement.dataset.ceId!=='home-lists-container'){
		$(BUILDER_TEMPLATES.add_section_bottom()).insertAfter(targetElement);
	}

	if(targetElement.dataset.ceId!=='hero-banner'){
		$(BUILDER_TEMPLATES.add_section_top()).insertBefore(targetElement);
	}

}
function onAddNewSectionClick(event){

	var addSectionElement = event.currentTarget.closest('.add-custom-section');
	if(!addSectionElement) return;
	var sectionTemplate = BUILDER_TEMPLATES.custom_section();
	var customSection;
	var targetSectionCeId;

	if(event.currentTarget.id==='add-section-top'){
		var targetElement = $(addSectionElement).nextAll('[data-ce-type="section"]:first')[0];
		var previousSection = $(targetElement).prevAll('[data-ce-type="section"]:first')[0];
		targetSectionCeId = $(previousSection).data('ce-id') //getting previous section ce id
		customSection = $(sectionTemplate).insertBefore($(targetElement));
	}
	
	if(event.currentTarget.id==='add-section-bottom'){
		var targetElement = $(addSectionElement).prevAll('[data-ce-type="section"]:first')[0];
		targetSectionCeId = $(targetElement).data('ce-id');
		customSection = $(sectionTemplate).insertAfter($(targetElement));
	}
	
	selectElement(customSection);

	$('.add-section').remove();

	appendHoverOptions(customSection[0])


	sendToEditor({
		action: 'addSection',
		ceData:{id: targetSectionCeId },
		htmlString: customSection[0].outerHTML
	});

	customSection.click(); //? Triggering click event so that the sidebar will be updated
}

function onColumnLayoutClick(event){
	var currentSection = event.target.closest('[data-ce-type=section]');
	var sectionContent = event.target.closest('.custom-section-content');
	var columnCount = parseInt(event.target.dataset.columns);
	sectionContent.classList.add(`columns-${columnCount}`)
	sectionContent.innerHTML = BUILDER_TEMPLATES['empty-columns']({ count: columnCount });
	event.target.closest('.select-column-container').remove();

	sendToEditor({
		action: 'replaceSectionLayout',
		ceData:{id: $(currentSection).data('ce-id')},
		htmlString: currentSection.outerHTML,
		styles: getLimitedStyles(currentSection, SECTION_ESSENTIALS)
	});
}

function appendDragDropTemplate(element){
	$(element).append(BUILDER_TEMPLATES.drag_drop());
}