@TestOn('vm')
library;

import 'dart:async';

import 'package:dom_builder/dom_builder.dart';
import 'package:dom_builder/src/dom_builder_generator_none.dart';
import 'package:html/parser.dart' as html_parse;
import 'package:test/test.dart';

import 'dom_builder_domtest.dart';

/// An object that notifies its changes to a [DSX] (`listenDSXValue`).
class _Observable {
  final StreamController<_Observable> _controller = StreamController.broadcast(
    sync: true,
  );

  String _value;

  _Observable(this._value);

  bool get hasListener => _controller.hasListener;

  set value(String value) {
    _value = value;
    _controller.add(this);
  }

  String toDSXValue() => _value;

  StreamSubscription listenDSXValue(void Function(dynamic event) listener) =>
      _controller.stream.listen(listener);
}

/// An object with a function as its DSX value.
class _WithFunctionValue {
  String Function() toDSXValue() =>
      () => 'from function';
}

/// A [DOMActionExecutor] that doesn't expect to be called.
class _NoActions extends DOMActionExecutor<TestNode> {}

void main() {
  group('SELECTElement with <optgroup>', () {
    const html =
        '<select>'
        '<option value="a">A</option>'
        '<optgroup label="G">'
        '<option value="b">B</option><option value="c" selected>C</option>'
        '</optgroup>'
        '</select>';

    SELECTElement parse() => $htmlRoot(html) as SELECTElement;

    test('parsed: the groups are kept', () {
      var select = parse();
      expect(select.buildHTML(), equals(html));
      expect(select.options.map((e) => e.value), equals(['a', 'b', 'c']));
      expect(select.hasOptions, isTrue);
    });

    test('selection of an option inside a group', () {
      var select = parse();
      expect(select.selectedValue, equals('c'));
      expect(select.getOptionByIndex(1)!.value, equals('b'));

      select.unselectAllOptions();
      expect(select.hasSelection, isFalse);

      expect(select.selectOption('b')!.value, equals('b'));
      expect(select.selectedValue, equals('b'));
    });

    test('copy does not share the nodes', () {
      var select = parse();
      var copy = select.copy();
      expect(copy.buildHTML(), equals(html));

      copy.unselectAllOptions();
      expect(copy.hasSelection, isFalse);
      expect(select.selectedValue, equals('c'));

      for (var option in select.options) {
        expect(option.parent, isNotNull);
        expect(copy.options, everyElement(isNot(same(option))));
      }
    });

    test('addOption and addOptions accept groups', () {
      DOMElement group(String label, String value) => DOMElement(
        'optgroup',
        attributes: {'label': label},
        content: OPTIONElement(value: value, text: value),
      );

      var select = SELECTElement(options: group('1', 'a'));
      select.addOption(group('2', 'b'));
      select.addOption('c');
      select.addOptions([group('3', 'd'), 'e']);

      expect(
        select.options.map((e) => e.value),
        equals(['a', 'b', 'c', 'd', 'e']),
      );
      expect(
        select.content!.map((e) => (e as DOMElement).tag),
        equals(['optgroup', 'optgroup', 'option', 'optgroup', 'option']),
      );
    });

    test('from nodes of package `html`', () {
      var node = html_parse.parseFragment(html).nodes.first;
      var select = SELECTElement(options: node.nodes.toList());
      expect(select.options.map((e) => e.value), equals(['a', 'b', 'c']));
    });
  });

  group('setAccessibility of a generated element', () {
    test('also sets and removes the attributes of the node', () {
      var generator = TestGenerator();
      var div = $div(content: 'x');
      var treeMap = generator.generateMapped(div);
      var node = treeMap.getMappedElement(div) as TestElem;

      div.setAccessibility(role: 'alert', aria: {'busy': true});
      expect(node.attributes['role'], equals('alert'));
      expect(node.attributes['aria-busy'], equals('true'));

      div.setAccessibility(aria: {'busy': null});
      expect(node.attributes.containsKey('aria-busy'), isFalse);
      expect(node.attributes['role'], equals('alert'));
    });
  });

  group('DSX', () {
    test('an observable object updates its element', () {
      var observable = _Observable('v1');
      var body = TestElem('body');

      var printed = <String>[];
      runZoned(
        () {
          var root = $div(content: '${observable.dsx()}');
          TestGenerator().generateMapped(root, parent: body);
        },
        zoneSpecification: ZoneSpecification(
          print: (self, parent, zone, line) => printed.add(line),
        ),
      );

      expect(printed, isEmpty);
      expect(body.text, equals('v1'));
      expect(observable.hasListener, isTrue);

      observable.value = 'v2';
      expect(body.text, equals('v2'));

      observable.value = 'v3';
      expect(body.text, equals('v3'));
    });

    test('an object with a function as its value', () {
      var div = $div(content: [_WithFunctionValue().dsx()]);
      var node = TestGenerator().generate(div)!;
      expect(node.text, equals('from function'));
    });
  });

  group('DOMTemplate', () {
    test('a block closed with a different key', () {
      const template = '{{:a}}x{{/b}}';
      expect(DOMTemplate.tryParse(template), isNull);
      expect(() => DOMTemplate.parse(template), throwsStateError);
    });

    test('an index of a List with spaces', () {
      expect(
        DOMTemplateVariable(['l', ' 1 ']).get({
          'l': ['a', 'b'],
        }),
        equals('b'),
      );
    });
  });

  group('DOMAction', () {
    test('an invalid line throws', () {
      for (var line in ['?? foo(a)', 'foo(a) ?? #b']) {
        expect(
          () => DOMAction.parse<TestNode>(_NoActions(), line),
          throwsArgumentError,
          reason: line,
        );
      }
    });
  });

  group('DOMGeneratorUnsupported', () {
    test('attributes are not supported', () {
      var generator = createDOMGeneratorWeb<TestNode>();
      var elem = TestElem('div');
      expect(
        () => generator.setAttribute(elem, 'id', 'x'),
        throwsUnsupportedError,
      );
      expect(
        () => generator.setResolvedAttribute(
          elem,
          'id',
          'x',
          booleanDefault: false,
          valueDefault: null,
        ),
        throwsUnsupportedError,
      );
    });
  });
}
