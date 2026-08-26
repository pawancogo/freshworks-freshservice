var BUILDER_TEMPLATES = HBSUtils.getTemplates('portal-builder');
var SECTION_ESSENTIALS = ['background-image', 'background-position-x', 'background-position-y', 'background-size', 'background-color'];
var newDesignerCardTranslations	 = {};

(function() {
	document.onkeydown = function(event) {
		if(!event.target.className.includes('fr-element'))
			return false;
	} 

	$(document).one('PageUpdate', function(){
		
		sendToEditor({
			action: 'updatePortalVariables',
			data:{
				currentLocale: I18n.locale
			}
		})

		CARDS = BuilderUtils.getCards();
		
		/**
		 * Performing the below in setTimeout, as this can be performed later after the main call stack is empty
		 */
		setTimeout(function(){ 
			BuilderUtils.syncCustomCardTranslations();
		}, 0)
		
		$('[data-ce-id=hero-banner]').click();
	});
	
	$(document)
		.on('mouseenter', "[data-ce='true']", function() {
			$(this).parents("[data-ce='true']").removeClass('hovered');
			$(this).addClass('hovered');
		})
		.on('mouseleave', "[data-ce='true']", function() {
			$(this).removeClass('hovered');
			$(this).parents("[data-ce='true']").addClass('hovered');
		});

	$(document).on('click', "[data-ce='true']", onEdit);
	$(document).on('click', "[data-ce-type='section'] .section-hover-options", onHoverOptionClick);
	$(document).on('click', "[data-ce-type='section'] .column-card", onColumnLayoutClick);
	$(document).on('click', ".add-section-text", onAddNewSectionClick);
	$(document).on('click', "[data-widget-name] .delete-widget", onDeleteWidget);

	// $(document)
	// 	.on('mouseenter', ".add-section-text", function(){
	// 		$('[data-ce-type="section"] .ui-resizable-handle')[0].style.pointerEvents = 'none';
	// 		$('.active-section .ui-resizable-handle')[0].style.pointerEvents = 'none';
	// 	})
	// 	.on('mouseleave', ".add-section-text", function(){
	// 		$('[data-ce-type="section"] .ui-resizable-handle')[0].style.pointerEvents = 'auto';
	// 		$('.active-section .ui-resizable-handle')[0].style.pointerEvents = 'auto';
	// 	});

		// $(document)
		// 	.on('mouseenter', '.active-section', function(){
		// 		$(".active-section").on( 'scroll', function(){
		// 			let height = parseInt($(".active-section")[0].style.height.replace("px", ''));
		// 		 $('.active-section .ui-resizable-handle')[0].style.top = height + $(".active-section")[0].scrollTop + 20 + 'px';
		// 		});
		// 	});

	$(document).on('PageUpdate', function() {
		document.querySelectorAll('[data-ce-type=section]').forEach(function(elem) {
			appendSectionEditorOptions(elem);
		});
  	})

	window.addEventListener('message', function(event) {
		if (event.origin !== window.location.origin) return;

		var data = event.data;
		var updateAction = builderUpdateActions[data.type];
		updateAction && updateAction(data);
	});
})();

function sendToEditor(data){
	window.parent.postMessage(data);
}

function onEdit(event) {
	if(!event.currentTarget.dataset.ceType || (document.getElementsByTagName('custom-editor').length && document.getElementsByTagName('custom-editor')[0].contains(event.currentTarget))) {
	  return;
	}

	event.stopPropagation();
	event.preventDefault();

	selectElement(event.currentTarget);
}

function selectElement(element) {
	element = element.length ? element[0] : element; // check if the element has jquery wrapper
	selectedElement = element;

	const ceData = getCeData(element.dataset);

	//TODO: Have common outline code for everything
	$('.selected-element').removeClass('selected-element');
	$('.outline-text').remove();
	if (element.matches('#cards-banner .card')) {
		element.classList.add('selected-element');
		element.insertAdjacentHTML('beforeend', '<div class="outline-text">' + I18n.t('portal.builder.card') + '</div>');
	} 

	$('[data-ce-type=section].active-section, [data-widget-name].active-widget').removeClass('active-section active-widget');
  element.dataset.widgetName && element.classList.add('active-widget');
	ceData.type==='section' && element.classList.add('active-section');

	if(ceData.type==='header'){
		$('[data-ce-type=header].active').removeClass('active');
		element.classList.add('active');
	}
	else{
		$('[data-ce-type=header].active').removeClass('active');
	}

	if (element.dataset.ceChildrenEditable) {
		ceData.childIds = Array.from(element.querySelectorAll('[data-ce-id]')).map(function(node) {
			return node.dataset.ceId;
		});
	}

	var computedStyle = getComputedStyle(element);

	var styleData = {
		backgroundColor: computedStyle.backgroundColor, 
		background: computedStyle.background,
		paddingTop: computedStyle.paddingTop,
		paddingRight: computedStyle.paddingRight,
		paddingBottom: computedStyle.paddingBottom,
		paddingLeft: computedStyle.paddingLeft,
		marginTop: computedStyle.marginTop,
		marginRight: computedStyle.marginRight,
		marginBottom: computedStyle.marginBottom,
		marginLeft: computedStyle.marginLeft
	};

	var parentSectionType = $(element).closest('[data-ce-type="section"]').data('ce-subtype');
	var ariaAttributes = getARIAattributes(element);
	var dataToSend = {
		action: 'edit', 
		ceData, 
		styleData,
		parentSectionType,
		ariaAttributes: ariaAttributes
	};

	if($(element).data('ce-type') === 'text'){
		if($(element).text() === '\n')
			$(element).empty();
		var translationData = getEditorTranslationData(element);
		dataToSend.ceData["translationPath"]=$(element).data('ce-translation');
		dataToSend.ceData["placeholders"]=translationData.placeholders;
		dataToSend['translation'] = translationData.translationHTML;
		dataToSend['translationText'] = translationData.translationText;
		window['designerFroalaInstance'] = new PortalDesginerFroala(element);
	}

	if($(element).data('ce-type') === 'section'){
		$('.add-section').remove(); //?removing previously added add-section buttons
		appendAddSection(element);
		// $(element).resizable({handles: 's'});
		// $(element).on('resizestop', function() {
		// 	let height = parseInt($(".active-section")[0].style.height.replace("px", '')) + 20;
		// 	$('.active-section .ui-resizable-handle')[0].style.top = height + $(".active-section")[0].scrollTop + 'px';
		// 	sendToEditor({
		// 		action: 'updateStyle',
		// 		ceId: element.getAttribute('data-ce-id'),
		// 		value: element.style.height
		// 	})
		// });
	}

	if(ceData.type === 'header') {
		dataToSend.elementProperties = {
			company_name: getCompanyName(),
			logo: getCompanyLogo(),
			phone_number: getPhoneNumber()
		}
	}

	if(ceData.type === 'card') {
		dataToSend.elementProperties = BuilderUtils.getCardProperties(element);
		dataToSend.cards = CARDS;
	}

	if(ceData.type === 'button'){
		dataToSend.elementProperties = getButtonProperties(element);
		dataToSend.styleData['alignment'] = element.classList[2]
	}

	if(ceData.type === 'image')
		dataToSend.elementProperties = getImageProperties(element);

	if(ceData.type === 'section' && ceData.subtype === 'cards') {
		dataToSend.elementProperties = { cardTemplate: element.dataset.cardTemplate };
		dataToSend.cards = CARDS;
	}

	sendToEditor(dataToSend);

	document.dispatchEvent(new CustomEvent('elementselected', {
		detail: {
			type: ceData.type,
			subtype: ceData.subtype,
			id: ceData.id
		}
	}));
}

function getARIAattributes(element) {
	var ariaAttributes = {};
	Array.from(element.attributes).forEach(function(attr) {
		if (attr.name === 'role' || attr.name.startsWith('aria-')) {
			ariaAttributes[attr.name] = attr.value;
		}
	});
	return ariaAttributes;
}

function getCeData(dataset) {
	var ceData = {};
	for (var name in dataset) {
		if (name.indexOf('ce') === 0 && name[2] && name[2] === name[2].toUpperCase())
			ceData[name[2].toLowerCase() + name.slice(3)] = dataset[name];
	}
	return ceData;
}

function getButtonProperties(element){
	var buttonElement = element.querySelector('button');
	var customButtonProperties = {};
	if (buttonElement.className == "custom") {
		customButtonProperties = {
			fontSize: buttonElement.style.fontSize,
			borderRadius: buttonElement.style.borderRadius,
			fontColor: buttonElement.style.color,
			fillColor: buttonElement.style.backgroundColor,
			borderColor: buttonElement.style.borderColor
		}
	}
	return {
		text: buttonElement.innerText,
		type: buttonElement.className,
		link: element.getAttribute('href'),
		translationPath: buttonElement.dataset.ceTranslation,
		customButtonProperties
	}
}

function getImageProperties(element){
	var imageElement = element.querySelector('img');
	return{
		size: element.style.width || window.getComputedStyle(element).width,
		link: element.getAttribute('href'),
		alt: imageElement.getAttribute('alt'),
		backgroundImage: imageElement.getAttribute('src')
	}
}

function getUniqId(){
	return Math.floor(Math.random(100)*Date.now());
}

function getEditorTranslationData(element){
	var tempElement = document.createElement("div");
	tempElement.innerHTML = element.innerHTML;
	var usedPlaceholders=[];
	tempElement.querySelectorAll('span.placeholder-text').forEach(function(span){
		var placeholder = span.dataset['ceIntlPlaceholder'];
		if(!placeholder) return;
		var placeholderArr=placeholder.split('.');
		if(!placeholderArr || !placeholderArr.length) return;
		let node=span;
		while(node.firstChild && node.firstChild.nodeType!==Node.TEXT_NODE){ //? As froala creates nested tags we are finding the text node
			node = node.firstChild;
		}//? after loop "node" will be pointing the node that contains the text node
		node.innerText=`%{${placeholderArr[1]}}`;
		usedPlaceholders.push(placeholder);
	})

	return {
		placeholders: Array.from(new Set(usedPlaceholders)),
		translationHTML: tempElement.innerHTML,
		translationText: tempElement.innerText
	}
}

function getLimitedStyles(element, essentialStyles) {
	var css = window.getComputedStyle(element);
	var styles = '';
	var elemStyle = element.getAttribute('style') || '';
  
	essentialStyles.forEach(function(style) {
	  if(elemStyle.indexOf(style) <0)
	  styles += ';' + style + ": " + css.getPropertyValue(style)
	})
  
	return styles;
	
}

function scrollToElement(element){
	element.scrollIntoView({ 
		behavior: 'smooth' 
	});
}
