(function ($) {
	DefaultCategoryNestedTree = function (categories) {
		this.nestedTree = new NestedField("");
		this.categories = categories;
		return this;
	};

	DefaultCategoryNestedTree.prototype = {
        initializeDefaultNestedField: function () {
            $("#defaultNestedTextarea").tabby();
            this.getValidationRules();
            this.nestedTree.readData(this.categories);
            $("#defaultNestedTextarea").val(this.nestedTree.toString());
            $("#default-nest-category").html(this.nestedTree.getCategory());
            this.onCategoryChange($('#default-nest-category'));
            this.onSubCategoryChange($('#default-nest-subcategory'));
		},
		thirdLevelStatus: function(){
			return this.nestedTree.third_level;
		},
		getChoicesAsString: function(choices){
			this.nestedTree.readData(choices);
			$("#defaultNestedTextarea").val(this.nestedTree.toString());
		},
		getAllChoices: function (dom) {
			this.nestedTree.readData($('#defaultNestedTextarea').val());
			return this.nestedTree.toArray();
        },
		showNestedTextarea: function () {
            $('#defaultNestedFieldPreview').slideToggle();
            $('#defaultNestedEdit').slideToggle().focus();
		},
		backToPreview: function () {
			this.nestedTree.readData($('#defaultNestedTextarea').val());
			$("#default-nest-category").html(this.nestedTree.getCategoryEscaped()).trigger("change");
			setTimeout(this.showNestedTextarea, 200);
		},
		onCategoryChange: function ($this) {
			$("#default-nest-subcategory").html(this.nestedTree.getSubcategoryEscaped(
                $this.children('option:selected').text()
            )).trigger("change");
		},
		onSubCategoryChange: function ($this) {
			$("#default-nest-item").html(this.nestedTree.getItemsEscaped(
                $("#default-nest-category option:selected").text(),
                $this.children("option:selected").text()
            ));
		},
		getValidationRules: function () {
			$.validator.addMethod("nestedTree", $.proxy(function (value, element, param) {
				_condition = true;
				this.nestedTree.readData(value);
			    _condition = this.nestedTree.second_level;
				return _condition;
			}, this), 'You need atleast one category & sub-category');
		},
		attachDefaultEvents: function () {
			this.initializeDefaultNestedField();
			$(document).off('.dialog');
			$(document).on('click.dialog', '#default-nested-edit-button', $.proxy(function (e) {
				e.stopPropagation();
				this.showNestedTextarea();
				$('.modal-body').animate({scrollTop : $("#defaultNestedEdit").position().top},200);
				return false;
			}, this));

			$(document).on('click.dialog', '#defaultNestedDoneEdit', $.proxy(function (e) {
				e.stopPropagation();
				if($('#defaultNestedTextarea').valid()){
					this.backToPreview();
				}
				return false;
			}, this));

			$(document).on('change.dialog', '#default-nest-category', $.proxy(function (e){
				e.stopPropagation();
				this.onCategoryChange($(e.target));
				return false;
			}, this));

			$(document).on('change.dialog', '#default-nest-subcategory', $.proxy(function (e){
				e.stopPropagation();
				this.onSubCategoryChange($(e.target));
				return false;
			}, this));
		}
	};
})(jQuery);