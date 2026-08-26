import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, triggerKeyEvent } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';

import textfieldMultiselect from 'freshservice/tests/pages/components/ui-components/form-fields/textfield-multiselect';

const DATA_LIST_VALUES = ['OK', 'warning', 'error', 'critical'];
const DATA_LIST_OBJECT_VALUES = [{value:'OK', disable: true}, {value:'warning'}, {value:'error'}, {value:'critical'}];

const DATA_LIST_OBJECT_VALUES_FORMAT_1 = [{text:'OK', disable: true}, {text:'warning'}, {text:'error'}, {text:'critical'}];
const DATA_FIELD_MAP_FORMAT_1 = {value:"text"};

module('Integration | Component | ui-components/form-fields/textfield-multiselect', function(hooks) {
  setupRenderingTest(hooks);

  test('it renders when passes empty value', async function(assert) {
    // Arrange
    this.set('dataList', null);

    // Act
    await render(hbs`
<UiComponents::FormFields::TextfieldMultiselect
        @dataList  	= {{this.dataList}}/>
    `);

    // Assert
    assert.equal(textfieldMultiselect.pill.length, 0, '0 pills rendered when empty value is passed');
  });

  test('it renders when passes 4 arrays of value', async function(assert) {
    // Arrange
    this.set('dataList', DATA_LIST_VALUES);

    // Act
    await render(hbs`
<UiComponents::FormFields::TextfieldMultiselect
        @dataList  	= {{this.dataList}}
        @letterCase	= {{"UPPER"}} />
    `);

    // Assert
    assert.equal(textfieldMultiselect.pill.length, 4, '4 pills rendered when empty value is passed');
  });

  test('it renders when passes 4 arrays of Object value passed with 1 disabled value', async function(assert) {
    // Arrange
    this.set('dataList', DATA_LIST_OBJECT_VALUES);

    // Act
    await render(hbs`
<UiComponents::FormFields::TextfieldMultiselect
        @dataList  	= {{this.dataList}}
        @letterCase	= {{"LOWER"}} />
    `);

    // Assert
    assert.equal(textfieldMultiselect.pill.length, 4, '4 pills rendered when object value is passed');
    assert.equal(textfieldMultiselect.pillClose.length, 3, '3 pills close option rendered when 4 object value is passed with 1 disabled value');
  });

  test('it renders when passes different data format of 4 Object value passed with 1 disabled value', async function(assert) {
    // Arrange
    this.set('dataList', DATA_LIST_OBJECT_VALUES_FORMAT_1);
    this.set('fieldMap', DATA_FIELD_MAP_FORMAT_1);

    // Act
    await render(hbs`
<UiComponents::FormFields::TextfieldMultiselect
        @dataList  	= {{this.dataList}}
        @fieldMap   = {{this.fieldMap}}
        @editable		= {{true}}/>
    `);

    // Assert
    assert.equal(textfieldMultiselect.pill.length, 4, '4 pills rendered when object value is passed');
    assert.equal(textfieldMultiselect.pillClose.length, 3, '3 pills close option rendered when 4 object value is passed with 1 disabled value');
  });

  test('it renders a pill and remove when click on remove icon.', async function(assert) {
    // Arrange
    this.set('dateList', ['OK'])
    this.set('onSeverityUpdate', (arr) => {
      this.set('dateList', arr)
    });

    // Act
    await render(hbs`
<UiComponents::FormFields::TextfieldMultiselect
        @dataList  	= {{this.dateList}}
        @editable		= {{true}}
        @onUpdate   = {{this.onSeverityUpdate}}/>
    `);
    await textfieldMultiselect.removePill();
    // Assert
    assert.equal(textfieldMultiselect.pill.length, 0, 'pills is removed when click on remove icon');
  });


  test('it render a pill and cick on it. pill is removed. the text moved to input text box for edit', async function(assert) {
    // Arrange
    this.set('dataList', ['OK']);
    this.set('onSeverityUpdate', (arr) => {
      this.set('dataList', arr)
    });

    // Act
    await render(hbs`
<UiComponents::FormFields::TextfieldMultiselect
        @dataList  	= {{this.dataList}}
        @editable		= {{true}}
        @onUpdate   = {{this.onSeverityUpdate}}/>
    `);
    await textfieldMultiselect.editPill();

    // Assert
    assert.equal(textfieldMultiselect.pill.length, 0, 'pills is removed and filled to input box when pill is clicked');
    assert.equal(textfieldMultiselect.value, 'OK', 'OK input value confirmed when click on OK pill');
  });

  test('remove a pill when Backspace key pressed', async function(assert) {
    // Arrange
    this.set('dataList', DATA_LIST_VALUES);
    this.set('onSeverityUpdate', (arr) => {
      this.set('dataList', arr)
    });

    // Act
    await render(hbs`
<UiComponents::FormFields::TextfieldMultiselect
        @dataList  	= {{this.dataList}}
        @editable		= {{true}}
        @onUpdate   = {{this.onSeverityUpdate}}/>
    `);
    await triggerKeyEvent(textfieldMultiselect.inputEle, 'keydown', textfieldMultiselect.backspaceKey);

    // Assert
    assert.equal(textfieldMultiselect.pill.length, 3, '1 pill removed when backspace key pressed');

  });


  test('add value through input  with separater Enter keypressed ', async function(assert) {
    // Arrange
    this.set('dataList', null);
    this.set('onSeverityUpdate', (arr) => {
      this.set('dataList', arr)
    });

    // Act
    await render(hbs`
<UiComponents::FormFields::TextfieldMultiselect
        @dataList  	= {{this.dataList}}
        @editable		= {{true}}
        @onUpdate   = {{this.onSeverityUpdate}}/>
    `);

    // Act fill text and Enter key pressed
    await textfieldMultiselect.fillInInput('warn');
    await triggerKeyEvent(textfieldMultiselect.inputEle, 'keydown', textfieldMultiselect.enterKey);

    // Assert
    assert.equal(textfieldMultiselect.pill.length, 1, '1 pill rendered when text set to input and Enter key pressed');
  });

  test('add value through input with separater collan keypressed', async function(assert) {
      // Arrange
      this.set('dataList', null);
      this.set('onSeverityUpdate', (arr) => {
        this.set('dataList', arr)
      });

      // Act
      await render(hbs`
<UiComponents::FormFields::TextfieldMultiselect
          @dataList  	= {{this.dataList}}
          @editable		= {{true}}
          @onUpdate   = {{this.onSeverityUpdate}}/>
      `);
    // Act fill text and colon key pressed
    await textfieldMultiselect.fillInInput('OK');
    await triggerKeyEvent(textfieldMultiselect.inputEle, 'keydown', textfieldMultiselect.colonKey);

    // Assert
    assert.equal(textfieldMultiselect.pill.length, 1, '1 pill rendered when text set to input and colon key pressed');
  });

  test('add value through input with separater comma keypressed', async function(assert) {
      // Arrange
      this.set('dataList', null);
      this.set('onSeverityUpdate', (arr) => {
        this.set('dataList', arr)
      });

      // Act
      await render(hbs`
<UiComponents::FormFields::TextfieldMultiselect
          @dataList  	= {{this.dataList}}
          @editable		= {{true}}
          @onUpdate   = {{this.onSeverityUpdate}}/>
      `);

    // Act fill text and comma key pressed
    await textfieldMultiselect.fillInInput('error');
    await triggerKeyEvent(textfieldMultiselect.inputEle, 'keydown', textfieldMultiselect.commaKey);

    // Assert
    assert.equal(textfieldMultiselect.pill.length, 1, '1 pill rendered when text set to input and Comma key pressed');
  });

  test('add value through input on blur action', async function(assert) {
    // Arrange
    this.set('dataList', null);
    this.set('onSeverityUpdate', (arr) => {
      this.set('dataList', arr)
    });

    // Act
    await render(hbs`
<UiComponents::FormFields::TextfieldMultiselect
        @dataList  	= {{this.dataList}}
        @editable		= {{true}}
        @onUpdate   = {{this.onSeverityUpdate}}/>
    `);

  // Act fill text and comma key pressed
  await textfieldMultiselect.fillInInput('critical');
  await textfieldMultiselect.blurInput();

  // Assert
  assert.equal(textfieldMultiselect.pill.length, 1, '1 pill rendered when text set to input on blur action');
});

test('can\'t remove a pill when input is disabled', async function(assert) {
	// Arrange
	this.set('dataList', DATA_LIST_OBJECT_VALUES);

	// Act
	await render(hbs`
<UiComponents::FormFields::TextfieldMultiselect
			@dataList  	= {{this.dataList}}
			@disabled		=	{{true}}
			@letterCase	= {{"LOWER"}} />
	`);

	// Assert
	assert.equal(textfieldMultiselect.pill.length, 4, '4 pills rendered when object value is passed');
	assert.equal(textfieldMultiselect.pillClose.length, 0, '0 pills have close option when it is disabled');
});

test('can\'t remove a pill when input is readonly', async function(assert) {
	// Arrange
	this.set('dataList', DATA_LIST_OBJECT_VALUES);

	// Act
	await render(hbs`
<UiComponents::FormFields::TextfieldMultiselect
			@dataList  	= {{this.dataList}}
			@readonly		=	{{true}}
			@letterCase	= {{"LOWER"}} />
	`);

	// Assert
	assert.equal(textfieldMultiselect.pill.length, 4, '4 pills rendered when object value is passed');
	assert.equal(textfieldMultiselect.pillClose.length, 0, '0 pills have close option when it is readonly');
});

});
