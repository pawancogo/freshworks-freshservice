(function($) {
  var WIDGET_TEMPLATES = HBSUtils.getTemplates('portal-builder/widgets');
  var widgetHtmlStrings = {};
  for (var name in WIDGET_TEMPLATES) {
    widgetHtmlStrings[name] = WIDGET_TEMPLATES[name]();
  }
  var sectionType;
  /**
   * dragleave event is fired in chrome when the dragged element leaves the drop target's children
   * This causes flickering while dragging and dropping
   * To prevent this, the target is cached on dragenter and checked if the target is the same on dragleave
   */
  var dragEnterTarget;

  $(document).on('PageUpdate', function(event) {
    if (event.detail.page !== 'portal_home') return;
    $('[data-ce-draggable]').attr('draggable', 'false');
  });

  document.addEventListener('elementselected', function(event) {
    if (event.detail.type !== 'section') return;

    removeDragAndDropEvents();

    var subtype = event.detail.subtype;
    var id = event.detail.id;

    var dropTarget;
    if (subtype === 'cards') {
      dropTarget = '#cards-banner';
      sectionType = 'cards';
    }
    else if (subtype === 'custom') {
      dropTarget = '[data-ce-id="' + id + '"] .custom-section-column';
      sectionType = 'custom';
    }

    attachDragAndDropEvents(dropTarget);
  });

  $(document).on('dragstart', '[data-ce-draggable]', dragOwnElements);
  $(document).on('dragend', '[data-ce-draggable]', onDragend);

  function attachDragAndDropEvents(dropTarget) {
    $(document)
      .on('dragenter.widget', dropTarget, onDragEnter)
      .on('dragleave.widget', dropTarget, onDragLeave)
      .on('dragover.widget', dropTarget, onDragOver)
      .on('drop.widget', dropTarget, onDrop);

    $(dropTarget + ' [data-ce-draggable]').attr('draggable', 'true');
  }

  function removeDragAndDropEvents() {
    $(document)
      .off('dragenter.widget')
      .off('dragleave.widget')
      .off('dragover.widget')
      .off('drop.widget');
      $('[data-ce-draggable]').attr('draggable', 'false');
  }

  function onDragEnter(event) {
    if (!event.originalEvent.dataTransfer.types.includes('ce-droppable')) return;

    dragEnterTarget = event.target;
    $(event.target).find('.drag-drop-container').remove();
  }

  function onDragLeave(event) {
    if (event.target !== dragEnterTarget) return false;

    if (!event.originalEvent.dataTransfer.types.includes('ce-droppable')) return;

    $('.drop-place').remove();
    if (!event.currentTarget.innerHTML.trim()) {
		  event.currentTarget.innerHTML = BUILDER_TEMPLATES['partials/drag-and-drop-placeholder']();
    }
  }

  function onDragOver(event) {
    if (event.originalEvent.dataTransfer.types.includes('ce-droppable')) {
      event.preventDefault();
      $('.drop-place').remove();
      
      var dropTarget = event.currentTarget;
      var widgetName = getWidgetName(event.originalEvent.dataTransfer.types);
      var dimensions = getDimensions(widgetHtmlStrings[widgetName], dropTarget);

      if (widgetName == 'text')
        dimensions = { width: dropTarget.offsetWidth + 'px', height: '20px'}

      var dropPlace = $(`<div class="drop-place" style="width: ${dimensions.width}; height: ${dimensions.height};"></div>`);
      
      if (sectionType === 'cards') {
        dropPlace.appendTo(dropTarget)
        return;
      }

      insertElement(dropPlace, dropTarget, event.clientY);
  
      return false;
    }
  }

  function onDrop(event) {
    event.stopPropagation();
    $('.drop-place').remove();

    const dragType = event.originalEvent.dataTransfer.getData('action');

    if (dragType === 'move')
      moveDroppedElement(event);
    else
      copyDroppedElement(event);

    var sectionElement = event.currentTarget.closest('.custom-section');
    sectionElement && sectionElement.querySelectorAll('.custom-section-column').forEach(function(element) {
      if (!element.innerHTML.trim())
      element.innerHTML = BUILDER_TEMPLATES['partials/drag-and-drop-placeholder']();
    });
    return false;
  }

  function copyDroppedElement(event) {
    if (sectionType === 'cards') {
      var titleTranslationPath = "portal.card_title_"+uuid();
      var contentTranslationPath = "portal.card_desc_"+uuid();
      var defaultCardTitle = I18n.t('portal.card.custom.title');
      var defaultCardDescription = I18n.t('portal.card.custom.desc');
      var cardData = {
        url: '',
        img: '/customer-satisfaction.svg',
        titleTranslationPath,
        contentTranslationPath, 
        title: defaultCardTitle,
        content: defaultCardDescription,
        isCustom: true,
        ceId: uuid()
      };
      
      CARDS.push(cardData);
      BuilderUtils.renderDefaultCards();
      selectElement($('.card').last());
      
      var stringifiedCards = BuilderUtils.getStringifiedCards();

      var script = `
        <script data-ce-id="default-cards-script">
          CARDS = ${stringifiedCards};
        </script>
        `;

      sendToEditor({
        action: 'updateOrAppendHTML',
        ceId: 'default-cards-script',
        html: script,
        newTranslations: {
          [titleTranslationPath]: defaultCardTitle,
          [contentTranslationPath]: defaultCardDescription
        }
      });
      return;
    }

    const widgetName = getWidgetName(event.originalEvent.dataTransfer.types);
    const element = $(WIDGET_TEMPLATES[widgetName]());
    if (!(widgetName === 'text'))
      element.append($(WIDGET_TEMPLATES['delete_widget']()));
    
    element.attr({
      draggable: 'true',
      'data-ce-draggable': 'true'
    });
    element.addClass('designer-widget');
    insertElement(element, event.currentTarget, event.clientY);
    selectElement(element);
    sendToEditor({
      action: 'addWidget',
      columnCeId: event.currentTarget.dataset['ceId'],
      nextSiblingCeId: element[0].nextElementSibling && element[0].nextElementSibling.dataset['ceId'],
      html: getProcessedHTML(element[0].outerHTML)
    });
  }

  function moveDroppedElement(event) {
    const ceId = event.originalEvent.dataTransfer.getData('ceId');
    var elem = $("[data-ce-id='" + ceId + "'");

    insertElement(elem, event.currentTarget, event.clientY);

    $(elem).show();

    selectElement(elem);

    const sectionElement = event.currentTarget.closest('.custom-section')
    sendToEditor({
      action: 'moveWidget',
      ceId: elem[0].dataset.ceId,
      template: sectionElement.dataset.ceTemplateName || 'home',
      columnCeId: event.currentTarget.dataset['ceId'],
      nextSiblingCeId: elem[0].nextElementSibling && elem[0].nextElementSibling.dataset['ceId']
    })
  }

  function dragOwnElements(event) {
    $('.active-widget').removeClass('active-widget');

    var ceId = event.currentTarget.getAttribute('data-ce-id');

    event.originalEvent.dataTransfer.clearData();
    event.originalEvent.dataTransfer.setData(event.currentTarget.getAttribute('data-widget-name') + '-widget', true);
    event.originalEvent.dataTransfer.setData('action','move');
    event.originalEvent.dataTransfer.setData('ceId', ceId);
    event.originalEvent.dataTransfer.setData('ce-droppable', 'true');

    setTimeout(function() {
      $('[data-ce-id="' + ceId + '"]').hide();
    }, 0);
  }

  function onDragend(event) {
    $(event.currentTarget).show();
  }

  /**
   * Get the dimensions for drop place
   * @param {string} htmlString string of widget's html
   * @param {Element} parentElement element to which the widget / drop place will be appended
   * @returns 
   */
  function getDimensions(htmlString, parentElement) {
    const element = $(htmlString);
    const { width, height } = getComputedStyle(element.appendTo(parentElement)[0]);
    element.remove();

    return {width, height};
  }

  function getProcessedHTML(html) {
		/* Remove the draggable attribute in elements */
		const clonedNodes = new DOMParser().parseFromString(html, 'text/html').body.childNodes;
		let processedHTML = '';
		clonedNodes.forEach((node) => {
      node.removeAttribute("draggable");
			processedHTML += node.outerHTML;
		});
		return processedHTML;
	}

  function insertElement(element, parent, clientY) {
   /* Check for the cursor position among the already available items in the parent
    * If the cursor position is above an already available item, insert the element before that item
    * Otherwise append the element to the parent
    */

    var elementAppended = false;

    $(parent).find('[data-widget-name]').each(function(index, item) {
      if (clientY < item.getBoundingClientRect().bottom) {
        element.insertBefore($(item));
        elementAppended = true;
        return false;
      }
    });

    if (!elementAppended) {
      element.appendTo(parent);
    }
  }

  function getWidgetName(dragDataTypes) {
    var widget = dragDataTypes
      .find(function (type) {
        return type.endsWith("-widget");
      })
    return widget ? widget.replace("-widget", "") : widget;
  }
})(jQuery);

function onDeleteWidget(event){
  event.preventDefault(); //! if stopPropagation used without prevent default ?builder=true is opened in new page
  event.stopPropagation();
  var currentWidget = event.currentTarget.parentElement;
  deleteWidget(event.currentTarget.parentElement);
}

function deleteWidget(currentWidget){
  var currentColumn = currentWidget.closest('.custom-section-column');
  var currentSection = currentColumn.closest("[data-ce-type='section']");
  currentWidget.remove();
  
  if(!currentColumn.children.length){
    $(currentColumn).append($(BUILDER_TEMPLATES['partials/drag-and-drop-placeholder']()));
  }
  else if(currentColumn.children.length===1 && currentColumn.children[0].className.includes('drag-drop-container')){
    currentColumn.children[0].style.display = 'flex';
  }

  sendToEditor({
    action: 'removeNode',
    ceData: {id: currentWidget.dataset.ceId}
  })

  selectElement(currentSection);
}
