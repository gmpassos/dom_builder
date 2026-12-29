import 'dart:collection';
import 'dart:math' as math;

import 'package:collection/collection.dart';
import 'package:swiss_knife/swiss_knife.dart';

import 'dom_builder_context.dart';
import 'dom_builder_helpers.dart';

/// CSS entries.
///
/// - CSS Specification: https://www.w3.org/Style/CSS/specs.en.html.
class CSS {
  static final RegExp entriesDelimiter = RegExp(r'\s*;\s*', multiLine: false);

  factory CSS([Object? css]) {
    if (css == null) return CSS._();

    if (css is CSS) return css;

    if (css is String) {
      return CSS.parse(css) ?? CSS._();
    } else if (css is List) {
      var listStr = css.map((e) => parseString(e)).whereType<String>().toList();
      return CSS.parseList(listStr) ?? CSS._();
    }

    throw StateError("Can't parse CSS: $css");
  }

  static CSS? parse(String? css) {
    var entries = _parseEntriesList(css);
    return CSS.parseList(entries);
  }

  static CSS? parseList(List<String> entries) {
    if (entries.isEmpty) return null;

    var cssEntries = <CSSEntry>[];

    String? comment;

    for (var i = 0; i < entries.length; ++i) {
      var e = entries[i];
      e = e.trim();
      if (e.isEmpty) continue;

      if (e.startsWith('/*') && e.endsWith('*/')) {
        comment = e;
      } else {
        var entry = CSSEntry.parse(e, comment);
        if (entry != null) {
          cssEntries.add(entry);
        }
        comment = null;
      }
    }

    var o = CSS._();
    o.putAll(cssEntries);
    return o;
  }

  static List<String> _parseEntriesList(String? css) {
    if (css == null || css.isEmpty) return <String>[];

    var delimiter = RegExp('[;"\'/]');

    var entries = <String>[];
    var cursor = 0;
    var entryStart = 0;
    late int commentStart;
    String? comment;

    while (cursor < css.length) {
      var idx = css.indexOf(delimiter, cursor);

      if (idx < 0) {
        var entryStr = css.substring(entryStart);
        if (entryStr.isNotEmpty) {
          if (comment != null) {
            entryStr = _cutString(
              entryStr,
              entryStart,
              commentStart,
              comment.length,
            );
            entries.add(comment);
          }
          entries.add(entryStr.trim());
        }
        entryStart = css.length;
        break;
      }

      var c = css.substring(idx, idx + 1);

      if (c == ';') {
        var entryStr = css.substring(entryStart, idx);
        if (entryStr.isNotEmpty) {
          if (comment != null) {
            entryStr = _cutString(
              entryStr,
              entryStart,
              commentStart,
              comment.length,
            );
            entries.add(comment);
          }
          entries.add(entryStr.trim());
        }
        entryStart = cursor = idx + 1;
        comment = null;
      } else if (c == '/') {
        var c2 = idx + 2 <= css.length ? css.substring(idx + 1, idx + 2) : '';

        if (c2 == '*') {
          var idx2 = css.indexOf('*/', idx + 2);

          if (idx2 > 0) {
            commentStart = idx;
            comment = css.substring(idx, idx2 + 2);
            cursor = idx2 + 2;
          } else {
            var entryStr = css.substring(entryStart, idx);
            if (entryStr.isNotEmpty) {
              if (comment != null) {
                entryStr = _cutString(
                  entryStr,
                  entryStart,
                  commentStart,
                  comment.length,
                );
                entries.add(comment);
              }
              entries.add(entryStr.trim());
            }
            entryStart = css.length;
            break;
          }
        } else {
          cursor = idx + 1;
        }
      } else {
        var idx2 = css.indexOf(c, idx + 1);

        if (idx2 < 0) {
          var entryStr = css.substring(entryStart);
          if (entryStr.isNotEmpty) {
            if (comment != null) {
              entryStr = _cutString(
                entryStr,
                entryStart,
                commentStart,
                comment.length,
              );
              entries.add(comment);
            }
            entries.add(entryStr.trim());
          }
          entryStart = css.length;
          break;
        }

        cursor = idx2 + 1;
      }
    }

    if (entryStart < css.length) {
      var entryStr = css.substring(entryStart);
      if (entryStr.isNotEmpty) {
        if (comment != null) {
          entryStr = _cutString(
            entryStr,
            entryStart,
            commentStart,
            comment.length,
          );
          entries.add(comment);
        }
        entries.add(entryStr.trim());
      }
    }

    return entries;
  }

  static String _cutString(
    String entryStr,
    int entryStart,
    int commentStart,
    int length,
  ) {
    commentStart -= entryStart;
    var prefix = entryStr.substring(0, commentStart);
    var suffix = entryStr.substring(commentStart + length);
    return prefix + suffix;
  }

  CSS._();

  CSS copy() => CSS(style);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CSS &&
          runtimeType == other.runtimeType &&
          isEqualsDeep(_entries, other._entries);

  @override
  int get hashCode => deepHashCode(_entries);

  bool get isEmpty => _entries.isEmpty;

  bool get isNoEmpty => !isEmpty;

  int get length => _entries.length;

  void putAllProperties(Map<String, dynamic> properties) {
    if (properties.isEmpty) return;

    for (var entry in properties.entries) {
      put(entry.key, entry.value);
    }
  }

  void putAll(List<CSSEntry> entries) {
    if (entries.isEmpty) return;

    for (var entry in entries) {
      putEntry(entry);
    }
  }

  void putAllIfAbsent(List<CSSEntry> entries) {
    if (entries.isEmpty) return;

    for (var entry in entries) {
      putEntryIfAbsent(entry);
    }
  }

  void putEntry<V extends CSSValue>(CSSEntry<V> entry) =>
      _putImpl(entry.name, entry, false);

  void putEntryIfAbsent<V extends CSSValue>(CSSEntry<V> entry) =>
      _putImpl(entry.name, entry, true);

  void put(String name, Object? value) => _putImpl(name, value, false);

  void putIfAbsent(String name, Object? value) => _putImpl(name, value, true);

  void _putImpl(String? name, Object? value, bool ifAbsent) {
    name = CSSEntry.normalizeName(name);
    if (name == null) return;

    if (ifAbsent) {
      var prev = _entries[name];
      if (prev != null) return;
    }

    if (value == null) {
      removeEntry(name);
      return;
    }

    switch (name) {
      case 'color':
        {
          color = value;
          break;
        }
      case 'background-color':
        {
          backgroundColor = value;
          break;
        }
      case 'background':
        {
          background = value;
          break;
        }
      case 'width':
        {
          width = value;
          break;
        }
      case 'height':
        {
          height = value;
          break;
        }
      case 'border':
        {
          border = value;
          break;
        }
      case 'opacity':
        {
          opacity = value;
          break;
        }
      case 'display':
        {
          display = value;
          break;
        }
      default:
        {
          CSSEntry? cssEntry;

          if (value is CSSEntry) {
            cssEntry = value;
          } else {
            var cssValue = CSSGeneric.from(value);
            if (cssValue == null) {
              throw StateError(
                "Can't parse CSS value with name '$name': $value",
              );
            }
            cssEntry = CSSEntry.from<CSSGeneric>(name, cssValue);
          }

          _addEntry(name, cssEntry);
          break;
        }
    }
  }

  CSSEntry<V>? removeEntry<V extends CSSValue>(String name) {
    var entry = _entries.remove(name);
    return entry as CSSEntry<V>?;
  }

  bool containsEntry<V extends CSSValue>(CSSEntry<V> entry) {
    var name = entry.name;
    var entry2 = _getEntry(name);
    return entry2 != null && entry2 == entry;
  }

  CSSEntry<V>? getEntry<V extends CSSValue>(String name) => _getEntry(name);

  V? get<V extends CSSValue>(String name) {
    var entry = _getEntry(name);
    return entry != null ? entry.value as V? : null;
  }

  String? getAsString<V extends CSSValue>(String name) {
    var entry = _getEntry(name);
    return entry?.valueAsString;
  }

  List<CSSEntry> getPossibleEntries() {
    var list = [
      _getEntry('color', sampleValue: CSSColor.parse('#000000')),
      _getEntry(
        'background-color',
        sampleValue: CSSColor.parse('rgba(0,0,0, 0.50)'),
      ),
      _getEntry(
        'width',
        sampleValue: CSSLength(1),
        defaultValue: CSSGeneric('auto'),
      ),
      _getEntry(
        'height',
        sampleValue: CSSLength(1),
        defaultValue: CSSGeneric('auto'),
      ),
      _getEntry('border', sampleValue: CSSBorder.parse('1px solid #000000')),
      _getEntry('opacity', sampleValue: CSSNumber(1)),
      _getEntry('display', sampleValue: CSSGeneric('inline')),
    ];

    var map = LinkedHashMap<String, CSSEntry>.fromEntries(
      list
          .where((e) => e != null)
          .whereType<CSSEntry<CSSValue>>()
          .map((e) => MapEntry(e.name, e)),
    );

    for (var entry in _entries.values) {
      if (map.containsKey(entry.name)) {
        continue;
      }
      map[entry.name] = entry;
    }

    return map.values.toList();
  }

  final LinkedHashMap<String, CSSEntry> _entries = LinkedHashMap();

  CSSEntry<V>? _getEntry<V extends CSSValue>(
    String name, {
    V? defaultValue,
    V? sampleValue,
  }) {
    var entry = _entries[name] as CSSEntry<V>?;
    if (entry != null) {
      if (sampleValue != null) {
        entry = CSSEntry<V>(name, entry.value, sampleValue: sampleValue);
      }
      return entry;
    }

    if (defaultValue != null || sampleValue != null) {
      return CSSEntry<V>(name, defaultValue, sampleValue: sampleValue);
    }

    return null;
  }

  void _addEntry<V extends CSSValue>(String name, CSSEntry<V>? entry) {
    if (entry == null || entry.value == null) {
      _entries.remove(name);
    } else {
      assert(name == entry.name, '$name != ${entry.name}');
      _entries[name] = entry;
    }
  }

  CSSEntry<CSSColor>? get color => _getEntry<CSSColor>('color');

  set color(Object? value) =>
      _addEntry('color', CSSEntry.from<CSSColor>('color', value));

  CSSEntry<CSSColor>? get backgroundColor =>
      _getEntry<CSSColor>('background-color');

  set backgroundColor(Object? value) => _addEntry(
    'background-color',
    CSSEntry.from<CSSColor>('background-color', value),
  );

  CSSEntry<CSSBackground>? get background =>
      _getEntry<CSSBackground>('background');

  set background(Object? value) => _addEntry(
    'background',
    CSSEntry.from<CSSBackground>('background', value),
  );

  CSSEntry<CSSLength>? get width => _getEntry<CSSLength>('width');

  set width(Object? value) =>
      _addEntry('width', CSSEntry.from<CSSLength>('width', value));

  CSSEntry<CSSLength>? get height => _getEntry<CSSLength>('height');

  set height(Object? value) =>
      _addEntry('height', CSSEntry.from<CSSLength>('height', value));

  CSSEntry<CSSBorder>? get border => _getEntry<CSSBorder>('border');

  set border(Object? value) =>
      _addEntry('border', CSSEntry.from<CSSBorder>('border', value));

  CSSEntry<CSSNumber>? get opacity => _getEntry<CSSNumber>('opacity');

  set opacity(Object? value) =>
      _addEntry('opacity', CSSEntry.from<CSSNumber>('opacity', value));

  CSSEntry<CSSGeneric>? get display => _getEntry<CSSGeneric>('display');

  set display(Object? value) =>
      _addEntry('display', CSSEntry.from<CSSGeneric>('display', value));

  String get style => toString();

  List<CSSEntry> get entries => List<CSSEntry>.from(_entries.values);

  List<String> get entriesAsString =>
      _entries.values.map((e) => e.toString(false)).toList();

  @override
  String toString([DOMContext? domContext]) {
    var s = StringBuffer();

    var cssEntries = _entries.values;
    var length = cssEntries.length;
    var finalIndex = length - 1;

    for (var i = 0; i < length; i++) {
      var cssEntry = cssEntries.elementAt(i);
      var finalEntry = i == finalIndex;
      _append(s, cssEntry, !finalEntry, domContext);
    }

    return s.toString();
  }

  void _append(
    StringBuffer s,
    CSSEntry entry,
    bool withDelimiter,
    DOMContext? domContext,
  ) {
    if (s.isNotEmpty) {
      s.write(' ');
    }
    var style = entry.toString(withDelimiter, domContext);
    s.write(style);
  }

  CSSValue? operator [](String key) => get(key);

  void operator []=(String key, value) => put(key, value);
}

/// A CSS entry (a pair of key and [CSSValue]).
class CSSEntry<V extends CSSValue> {
  static String? normalizeName(String? name) {
    if (name == null) return null;
    return name.trim().toLowerCase();
  }

  static final RegExp pairDelimiter = RegExp(r'\s*:\s*', multiLine: false);

  /// The name/key of the [CSS] entry.
  final String name;

  /// The [CSSValue] of the entry.
  V? value;

  /// A sample value for this [CSS] entry (based on [name]).
  V? sampleValue;

  String? _comment;

  CSSEntry(String name, V? value, {V? sampleValue, String? comment})
    : this._(
        normalizeName(name)!,
        value,
        sampleValue: sampleValue,
        comment: comment,
      );

  CSSEntry._(this.name, this.value, {this.sampleValue, this._comment});

  static CSSEntry<V>? from<V extends CSSValue>(
    String name,
    Object? value, [
    String? comment,
  ]) {
    if (value == null) return null;

    if (value is CSSEntry) {
      // Keep the comment of the source entry:
      return CSSEntry<V>(
        name,
        value.value as V?,
        comment: comment ?? value._comment,
      );
    } else if (value is CSSValue) {
      return CSSEntry<V>(name, value as V, comment: comment);
    } else if (value is String) {
      var cssValue = CSSValue.parseByName(value, name);
      return CSSEntry<V>(name, cssValue as V?, comment: comment);
    }

    return null;
  }

  static CSSEntry<V>? parse<V extends CSSValue>(
    String entry, [
    String? comment,
  ]) {
    var delimiter = pairDelimiter.firstMatch(entry);
    if (delimiter == null) return null;

    var name = normalizeName(entry.substring(0, delimiter.start));
    if (name == null) return null;

    var value = entry.substring(delimiter.end).trim();

    var cssValue = CSSValue.from(value, name) as V?;

    if (comment != null && comment.contains('DOMContext-original-value:')) {
      var idx = comment.indexOf('DOMContext-original-value:');
      var originalValueStr = comment.substring(idx + 26).trim();
      if (originalValueStr.endsWith('*/')) {
        originalValueStr = originalValueStr
            .substring(0, originalValueStr.length - 2)
            .trim();
      }

      if (originalValueStr.isNotEmpty) {
        var originalValue = CSSValue.from(originalValueStr, name) as V?;
        // If it can't be parsed, keeps the resolved value and the comment.
        if (originalValue != null) {
          cssValue = originalValue;
          comment = null;
        }
      }
    }

    return CSSEntry<V>._(name, cssValue, comment: comment);
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CSSEntry && name == other.name && value == other.value);

  @override
  int get hashCode => name.hashCode ^ value.hashCode;

  /// Returns [value] as [String].
  String get valueAsString => value != null ? value.toString() : '';

  /// Returns [sampleValue] as [String].
  String get sampleValueAsString =>
      sampleValue != null ? sampleValue.toString() : '';

  @override
  String toString([bool withDelimiter = false, DOMContext? domContext]) {
    var valueStr = value?.toString(domContext) ?? 'initial';

    String? commentStr = '';
    if (_comment != null && _comment!.isNotEmpty) {
      commentStr = _comment;
      if (!commentStr!.startsWith('/*')) {
        commentStr = '/*$commentStr';
      }
      if (!commentStr.endsWith('*/')) {
        commentStr = '$commentStr*/';
      }
    }

    String s;
    if (withDelimiter) {
      s = '$name: $valueStr$commentStr;';
    } else {
      s = '$name: $valueStr$commentStr';
    }

    return s;
  }
}

/// Base class for [CSSEntry] values.
abstract class CSSValue {
  static CSSValue? from(Object value, [String? name]) {
    if (name != null && name.isNotEmpty) {
      return CSSValue.parseByName(value, name);
    }

    CSSValue? cssValue;

    cssValue = CSSNumber.from(value);
    if (cssValue != null) return cssValue;

    cssValue = CSSLength.from(value);
    if (cssValue != null) return cssValue;

    cssValue = CSSColor.from(value);
    if (cssValue != null) return cssValue;

    cssValue = CSSURL.from(value);
    if (cssValue != null) return cssValue;

    cssValue = CSSFunction.from(value);
    if (cssValue != null) return cssValue;

    return CSSGeneric.from(value);
  }

  static CSSValue? parseByName(Object value, String name) {
    switch (name) {
      case 'color':
        return CSSColor.from(value);
      case 'background-color':
        return CSSColor.from(value);
      case 'background':
        return CSSBackground.from(value);
      case 'width':
        return CSSLength.from(value);
      case 'height':
        return CSSLength.from(value);
      case 'border':
        return CSSBorder.from(value);
      case 'opacity':
        return CSSNumber.from(value);
      case 'display':
        return CSSGeneric.from(value);
      default:
        return CSSValue.from(value);
    }
  }

  CSSValue();

  CSSFunction? _cssFunction;

  CSSValue.fromFunction(this._cssFunction);

  CSSFunction? get function => _cssFunction;

  bool get isFunction => _cssFunction != null;

  CSSValue.fromCalc(CSSCalc calc) : this.fromFunction(calc);

  CSSCalc? get calc {
    var cssFunction = _cssFunction;
    return cssFunction is CSSCalc ? cssFunction : null;
  }

  bool get isCalc => _cssFunction is CSSCalc;

  @override
  String toString([DOMContext? domContext]) {
    return toStringCalc(domContext) ?? '';
  }

  String? toStringCalc([DOMContext? domContext]) {
    return isFunction ? _cssFunction!.toString(domContext) : null;
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CSSValue &&
          runtimeType == other.runtimeType &&
          _cssFunction == other._cssFunction;

  @override
  int get hashCode => _cssFunction != null ? _cssFunction.hashCode : 0;
}

enum CalcOperation { sum, subtract, multiply, divide }

CalcOperation? getCalcOperation(String? op) {
  if (op == null) return null;
  op = op.trim();
  if (op.isEmpty) return null;

  switch (op) {
    case '+':
      return CalcOperation.sum;
    case '-':
      return CalcOperation.subtract;
    case '*':
      return CalcOperation.multiply;
    case '/':
      return CalcOperation.divide;
    default:
      return null;
  }
}

String? getCalcOperationSymbol(CalcOperation? op) {
  if (op == null) return null;

  switch (op) {
    case CalcOperation.sum:
      return '+';
    case CalcOperation.subtract:
      return '-';
    case CalcOperation.multiply:
      return '*';
    case CalcOperation.divide:
      return '/';
  }
}

num computeCalcOperationSymbol(CalcOperation op, num a, num b) {
  switch (op) {
    case CalcOperation.sum:
      return a + b;
    case CalcOperation.subtract:
      return a - b;
    case CalcOperation.multiply:
      return a * b;
    case CalcOperation.divide:
      return a / b;
  }
}

/// Base class for a [CSSValue] that is a [CSS] function.
abstract class CSSFunction extends CSSValue {
  static CSSFunction? from(Object? o) {
    if (o == null) return null;

    if (o is CSSCalc) {
      return o;
    } else if (o is CSSMax) {
      return o;
    } else if (o is CSSMin) {
      return o;
    } else if (o is String) {
      return CSSFunction.parse(o);
    }

    return null;
  }

  static CSSFunction? parse(String? s) {
    CSSFunction? cssF = CSSCalc.parse(s);
    if (cssF != null) return cssF;

    cssF = CSSMax.parse(s);
    if (cssF != null) return cssF;

    cssF = CSSMin.parse(s);
    if (cssF != null) return cssF;

    return null;
  }

  CSSUnit? computeUnit([DOMContext? domContext]);

  CSSValue? compute([DOMContext? domContext]);

  static CSSValue? computeValue(CSSValue cssValue, [DOMContext? domContext]) {
    if (cssValue is CSSFunction) {
      return cssValue.compute(domContext);
    } else if (cssValue.isFunction) {
      return CSSFunction.computeValue(cssValue._cssFunction!, domContext);
    } else if (cssValue is CSSNumber) {
      return cssValue;
    } else if (cssValue is CSSLength) {
      var resolved = CSSLength.resolveValue(
        domContext,
        cssValue.value,
        cssValue.unit,
      );
      return resolved;
    }
    return null;
  }
}

/// A [CSS] `calc(...)` value.
class CSSCalc extends CSSFunction {
  static final RegExp pattern = RegExp(
    r'^\s*calc\((.*?)\)\s*$',
    caseSensitive: false,
    multiLine: false,
  );

  /// Splits an expression at its first operator: `a`, the operator and `b`.
  ///
  /// These are part of `a`, and not an operator:
  /// - Its sign: `-10px`.
  /// - Anything inside parentheses: `var(--gap)`.
  /// - A `-` before a letter, as in an identifier: `fit-content`.
  static final RegExp patternExpressionOperation = RegExp(
    r'^\s*((?!\s)[+-]?'
    r'(?:\((?:[^()]|\([^()]*\))*\)|[^()*/+-]|-(?=[a-z_]))+?)'
    r'\s*([*/+]|-(?![a-z_]))\s*(.*?)\s*$',
    caseSensitive: false,
    multiLine: false,
  );

  final String a;
  final CalcOperation? operation;
  final String? b;

  CSSCalc.simpleExpression(this.a) : operation = null, b = null, super();

  CSSCalc.withOperation(this.a, this.operation, this.b) : super();

  static CSSCalc? from(Object? calc) {
    if (calc == null) return null;

    if (calc is CSSCalc) {
      return calc;
    } else if (calc is String) {
      return CSSCalc.parse(calc);
    }

    return null;
  }

  static CSSCalc? parse(String? calc) {
    if (calc == null) return null;
    calc = _toLowerCaseCSS(calc.trim());
    if (calc.isEmpty) return null;

    var match = pattern.firstMatch(calc);
    if (match == null) return null;

    var expression = match.group(1)!;

    var matchExpresionOp = patternExpressionOperation.firstMatch(expression);

    if (matchExpresionOp != null) {
      var a = matchExpresionOp.group(1)!;
      var op = getCalcOperation(matchExpresionOp.group(2));
      var b = matchExpresionOp.group(3);
      return CSSCalc.withOperation(a, op, b);
    } else {
      return CSSCalc.simpleExpression(expression.trim());
    }
  }

  bool get hasOperation => operation != null;

  String? get operationSymbol => getCalcOperationSymbol(operation);

  @override
  String toString([DOMContext? domContext]) {
    if (hasOperation) {
      return 'calc($a $operationSymbol $b)';
    } else {
      return 'calc($a)';
    }
  }

  @override
  CSSUnit? computeUnit([DOMContext? domContext]) {
    var valA = CSSValue.from(a);
    if (valA == null) return null;
    var compA = CSSFunction.computeValue(valA);
    if (compA == null) return null;

    if (operation != null) {
      var valB = CSSValue.from(b!);
      if (valB == null) return null;
      var compB = CSSFunction.computeValue(valB);
      if (compB == null) return null;

      if (compA is CSSLength && compB is CSSLength) {
        if (compA.unit == compB.unit) {
          return compA.unit;
        } else {
          return null;
        }
      } else {
        return null;
      }
    } else if (compA is CSSLength) {
      return compA.unit;
    }

    return null;
  }

  @override
  CSSValue? compute([DOMContext? domContext]) {
    var valA = CSSValue.from(a);
    if (valA == null) return null;
    var compA = CSSFunction.computeValue(valA);
    if (compA == null) return null;

    if (operation != null) {
      var valB = CSSValue.from(b!);
      if (valB == null) return null;
      var compB = CSSFunction.computeValue(valB);
      if (compB == null) return null;

      if (compA is CSSLength && compB is CSSLength) {
        if (compA.unit == compB.unit) {
          var val = computeCalcOperationSymbol(
            operation!,
            compA.value,
            compB.value,
          );
          return CSSLength(val, compB.unit);
        } else {
          return null;
        }
      } else if (compA is CSSNumber && compB is CSSNumber) {
        var val = computeCalcOperationSymbol(
          operation!,
          compA.value!,
          compB.value!,
        );
        return CSSNumber(val);
      } else {
        return null;
      }
    }

    return compA;
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CSSCalc &&
          runtimeType == other.runtimeType &&
          a == other.a &&
          operation == other.operation &&
          b == other.b;

  @override
  int get hashCode => a.hashCode ^ operation.hashCode ^ b.hashCode;
}

/// A [CSS] `max(...)` value.
class CSSMax extends CSSFunction {
  static final RegExp pattern = RegExp(
    r'^\s*max\((.*?)\)\s*$',
    caseSensitive: false,
    multiLine: false,
  );

  static final RegExp patternArgsDelimiter = RegExp(
    r'\s*,\s*',
    multiLine: false,
  );

  final List<String> args;

  CSSMax(List<String> args) : args = _normalizeArgs(args);

  static List<String> _normalizeArgs(List<String> args) =>
      args.map((e) => e.trim()).where((e) => e.isNotEmpty).toList();

  static CSSMax? from(Object? o) {
    if (o == null) return null;

    if (o is CSSMax) {
      return o;
    } else if (o is String) {
      return CSSMax.parse(o);
    }

    return null;
  }

  static CSSMax? parse(String? s) {
    if (s == null) return null;
    s = _toLowerCaseCSS(s.trim());
    if (s.isEmpty) return null;

    var match = pattern.firstMatch(s);
    if (match == null) return null;

    var call = match.group(1)!;

    var args = call.split(patternArgsDelimiter);
    args = _normalizeArgs(args);

    if (args.isNotEmpty) {
      return CSSMax(args);
    }

    return null;
  }

  @override
  String toString([DOMContext? domContext]) {
    return 'max(${args.join(', ')})';
  }

  @override
  CSSUnit? computeUnit([DOMContext? domContext]) {
    if (args.isEmpty) return null;

    var values = args.map((a) => CSSValue.from(a)).toList();
    var valuesNotNull = values.nonNulls.toList();
    if (valuesNotNull.length != values.length) return null;

    var computed = valuesNotNull
        .map((a) => CSSFunction.computeValue(a))
        .toList();
    var computedNotNull = computed.nonNulls.toList();
    if (computedNotNull.length != computed.length) return null;

    var computedCSSLength = computedNotNull.whereType<CSSLength>();

    if (computedCSSLength.length == computedNotNull.length) {
      var firstUnit = computedCSSLength.first.unit;

      if (computedCSSLength.every((a) => a.unit == firstUnit)) {
        return firstUnit;
      }
    }

    return null;
  }

  @override
  CSSValue? compute([DOMContext? domContext]) {
    if (args.isEmpty) return null;

    var values = args.map((a) => CSSValue.from(a)).toList();
    var valuesNotNull = values.nonNulls.toList();
    if (valuesNotNull.length != values.length) return null;

    var computed = valuesNotNull
        .map((a) => CSSFunction.computeValue(a))
        .toList();
    var computedNotNull = computed.nonNulls.toList();
    if (computedNotNull.length != computed.length) return null;

    var computedCSSLength = computedNotNull.whereType<CSSLength>();

    if (computedCSSLength.length == computedNotNull.length) {
      var firstUnit = computedCSSLength.first.unit;

      if (computedCSSLength.every((a) => a.unit == firstUnit)) {
        var maxVal = computedCSSLength.map((a) => a.value).max;
        return CSSLength(maxVal, firstUnit);
      }
    }

    var computedCSSNumber = computedNotNull.whereType<CSSNumber>();

    if (computedCSSNumber.length == computedNotNull.length) {
      var maxVal = computedCSSNumber.map((a) => a.value ?? 0).max;
      return CSSNumber(maxVal);
    }

    return null;
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CSSMax &&
          runtimeType == other.runtimeType &&
          ListEquality<String>().equals(args, other.args);

  @override
  int get hashCode => ListEquality<String>().hash(args);
}

/// A [CSS] `min(...)` value.
class CSSMin extends CSSFunction {
  static final RegExp pattern = RegExp(
    r'^\s*min\((.*?)\)\s*$',
    caseSensitive: false,
    multiLine: false,
  );

  static final RegExp patternArgsDelimiter = RegExp(
    r'\s*,\s*',
    multiLine: false,
  );

  final List<String> args;

  CSSMin(List<String> args) : args = _normalizeArgs(args);

  static List<String> _normalizeArgs(List<String> args) =>
      args.map((e) => e.trim()).where((e) => e.isNotEmpty).toList();

  static CSSMin? from(Object? o) {
    if (o == null) return null;

    if (o is CSSMin) {
      return o;
    } else if (o is String) {
      return CSSMin.parse(o);
    }

    return null;
  }

  static CSSMin? parse(String? s) {
    if (s == null) return null;
    s = _toLowerCaseCSS(s.trim());
    if (s.isEmpty) return null;

    var match = pattern.firstMatch(s);
    if (match == null) return null;

    var call = match.group(1)!;

    var args = call.split(patternArgsDelimiter);
    args = _normalizeArgs(args);

    if (args.isNotEmpty) {
      return CSSMin(args);
    }

    return null;
  }

  @override
  String toString([DOMContext? domContext]) {
    return 'min(${args.join(', ')})';
  }

  @override
  CSSUnit? computeUnit([DOMContext? domContext]) {
    if (args.isEmpty) return null;

    var values = args.map((a) => CSSValue.from(a)).toList();
    var valuesNotNull = values.nonNulls.toList();
    if (valuesNotNull.length != values.length) return null;

    var computed = valuesNotNull
        .map((a) => CSSFunction.computeValue(a))
        .toList();
    var computedNotNull = computed.nonNulls.toList();
    if (computedNotNull.length != computed.length) return null;

    var computedCSSLength = computedNotNull.whereType<CSSLength>();

    if (computedCSSLength.length == computedNotNull.length) {
      var firstUnit = computedCSSLength.first.unit;

      if (computedCSSLength.every((a) => a.unit == firstUnit)) {
        return firstUnit;
      }
    }

    return null;
  }

  @override
  CSSValue? compute([DOMContext? domContext]) {
    if (args.isEmpty) return null;

    var values = args.map((a) => CSSValue.from(a)).toList();
    var valuesNotNull = values.nonNulls.toList();
    if (valuesNotNull.length != values.length) return null;

    var computed = valuesNotNull
        .map((a) => CSSFunction.computeValue(a))
        .toList();
    var computedNotNull = computed.nonNulls.toList();
    if (computedNotNull.length != computed.length) return null;

    var computedCSSLength = computedNotNull.whereType<CSSLength>();

    if (computedCSSLength.length == computedNotNull.length) {
      var firstUnit = computedCSSLength.first.unit;

      if (computedCSSLength.every((a) => a.unit == firstUnit)) {
        var minVal = computedCSSLength.map((a) => a.value).min;
        return CSSLength(minVal, firstUnit);
      }
    }

    var computedCSSNumber = computedNotNull.whereType<CSSNumber>();

    if (computedCSSNumber.length == computedNotNull.length) {
      var minVal = computedCSSNumber.map((a) => a.value ?? 0).min;
      return CSSNumber(minVal);
    }

    return null;
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CSSMin &&
          runtimeType == other.runtimeType &&
          ListEquality<String>().equals(args, other.args);

  @override
  int get hashCode => ListEquality<String>().hash(args);
}

/// A generic [CSS] value.
class CSSGeneric extends CSSValue {
  String value;

  CSSGeneric(this.value);

  static CSSGeneric? from(Object? value) {
    if (value == null) return null;

    if (value is CSSGeneric) return value;

    if (value is String) {
      return CSSGeneric.parse(value);
    }

    return null;
  }

  static CSSGeneric? parse(String? value) {
    if (value == null) return null;
    value = value.trim();
    if (value.isEmpty) return null;
    return CSSGeneric(value);
  }

  @override
  String toString([DOMContext? domContext]) {
    return super.toStringCalc(domContext) ?? value;
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) || (other is CSSGeneric && value == other.value);

  @override
  int get hashCode => value.hashCode;
}

/// The [CSS] numeric units.
enum CSSUnit {
  px,
  cm,
  mm,
  inches,
  pt,
  pc,
  em,
  ex,
  ch,
  rem,
  vw,
  vh,
  vmin,
  vmax,
  percent,
}

bool isCSSViewportUnit(CSSUnit unit) {
  return unit == CSSUnit.vw ||
      unit == CSSUnit.vh ||
      unit == CSSUnit.vmin ||
      unit == CSSUnit.vmax;
}

CSSUnit? parseCSSUnit(String? unit, [CSSUnit? def]) {
  if (unit == null) return def;
  unit = unit.trim().toLowerCase();
  if (unit.isEmpty) return def;

  switch (unit) {
    case 'px':
      return CSSUnit.px;
    case 'cm':
      return CSSUnit.cm;
    case 'mm':
      return CSSUnit.mm;
    case 'inches':
      return CSSUnit.inches;
    case 'pt':
      return CSSUnit.pt;
    case 'pc':
      return CSSUnit.pc;
    case 'em':
      return CSSUnit.em;
    case 'ex':
      return CSSUnit.ex;
    case 'ch':
      return CSSUnit.ch;
    case 'rem':
      return CSSUnit.rem;
    case 'vw':
      return CSSUnit.vw;
    case 'vh':
      return CSSUnit.vh;
    case 'vmin':
      return CSSUnit.vmin;
    case 'vmax':
      return CSSUnit.vmax;
    case '%':
      return CSSUnit.percent;
    default:
      return def;
  }
}

String? getCSSUnitName(CSSUnit? unit, [CSSUnit? def]) {
  unit ??= def;
  if (unit == null) return null;

  switch (unit) {
    case CSSUnit.px:
      return 'px';
    case CSSUnit.cm:
      return 'cm';
    case CSSUnit.mm:
      return 'mm';
    case CSSUnit.inches:
      return 'inches';
    case CSSUnit.pt:
      return 'pt';
    case CSSUnit.pc:
      return 'pc';
    case CSSUnit.em:
      return 'em';
    case CSSUnit.ex:
      return 'ex';
    case CSSUnit.ch:
      return 'ch';
    case CSSUnit.rem:
      return 'rem';
    case CSSUnit.vw:
      return 'vw';
    case CSSUnit.vh:
      return 'vh';
    case CSSUnit.vmin:
      return 'vmin';
    case CSSUnit.vmax:
      return 'vmax';
    case CSSUnit.percent:
      return '%';
  }
}

/// A [CSS] value that represents a length with a [unit].
class CSSLength extends CSSValue {
  static final RegExp pattern = RegExp(
    r'^\s*(-?\d+(?:\.\d+)?|-?\.\d+)(%|\w+)?\s*$',
    multiLine: false,
  );

  num value;

  CSSUnit unit;

  CSSLength(this.value, [this.unit = CSSUnit.px]);

  CSSLength.fromCalc(super.calc)
    : value = 0,
      unit = CSSUnit.px,
      super.fromCalc();

  CSSLength.fromFunction(CSSFunction super.f)
    : value = 0,
      unit = CSSUnit.px,
      super.fromFunction();

  static CSSLength? from(Object? value) {
    if (value == null) return null;

    if (value is CSSLength) return value;

    if (value is String) {
      var f = CSSFunction.parse(value);

      if (f != null) {
        if (f is CSSCalc && !f.hasOperation) {
          var calcLength = CSSLength.parse(f.a);
          if (calcLength.toString() == f.a) {
            return calcLength;
          }
        }

        return CSSLength.fromFunction(f);
      } else {
        return CSSLength.parse(value);
      }
    }

    return null;
  }

  static CSSLength? parse(String? value) {
    if (value == null) return null;

    var match = pattern.firstMatch(value);
    if (match == null) return null;

    var nStr = match.group(1);

    num n;
    if (isInt(nStr)) {
      n = parseInt(nStr)!;
    } else if (isDouble(nStr)) {
      n = parseDouble(nStr)!;
    } else {
      return null;
    }

    var unit = parseCSSUnit(match.group(2), CSSUnit.px)!;

    return CSSLength(n, unit);
  }

  /// Returns [true] if [unit] is of type `px`.
  bool get isPx => unit == CSSUnit.px;

  /// Returns [true] if [unit] is of type `%`.
  bool get isPercent => unit == CSSUnit.percent;

  @override
  String toString([DOMContext? domContext]) {
    if (isFunction) {
      var function = this.function!;
      var computed = function.compute(domContext);

      if (computed != null) {
        if (computed is CSSLength) {
          var valueStr = resolveValueAsString(
            domContext,
            computed.value,
            computed.unit,
          );
          return valueStr;
        } else {
          return computed.toString(domContext);
        }
      } else {
        return function.toString(domContext);
      }
    }

    var valueStr = resolveValueAsString(domContext, value, unit);
    return valueStr;
  }

  static String valueToString(num value, CSSUnit unit) {
    var unitName = getCSSUnitName(unit);
    var n = value.toString();
    if (value is! int && n.endsWith('.0')) {
      n = n.substring(0, n.length - 2);
    }

    return '$n$unitName';
  }

  static String resolveValueAsString(
    DOMContext? domContext,
    num value,
    CSSUnit unit, {
    bool originalValueAsComment = true,
  }) {
    if (domContext != null &&
        domContext.resolveCSSViewportUnit &&
        isCSSViewportUnit(unit) &&
        domContext.viewport != null) {
      var resolvedViewport = domContext.resolveCSSViewportUnitValue(
        value,
        unit,
        originalValueAsComment: originalValueAsComment,
      );
      return resolvedViewport;
    } else {
      return valueToString(value, unit);
    }
  }

  static CSSLength resolveValue(
    DOMContext? domContext,
    num value,
    CSSUnit unit, {
    bool originalValueAsComment = true,
  }) {
    if (domContext != null &&
        domContext.resolveCSSViewportUnit &&
        isCSSViewportUnit(unit) &&
        domContext.viewport != null) {
      var resolvedViewport = domContext.resolveViewportCSSLength(value, unit);
      return resolvedViewport;
    } else {
      return CSSLength(value, unit);
    }
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CSSLength &&
          value == other.value &&
          unit == other.unit &&
          function == other.function);

  @override
  int get hashCode => isFunction ? super.hashCode : value.hashCode ^ unit.index;
}

/// A [CSS] value that represents a number (without a unit).
class CSSNumber extends CSSValue {
  static final RegExp pattern = RegExp(
    r'^\s*(-?\d+(?:\.\d+)?|-?\.\d+)\s*$',
    multiLine: false,
  );

  num? _value;

  CSSNumber(num? value) : _value = value ?? 0;

  CSSNumber.fromCalc(super.calc) : super.fromCalc();

  CSSNumber.fromFunction(CSSFunction super.calc) : super.fromFunction();

  static CSSNumber? from(Object? value) {
    if (value == null) return null;

    if (value is CSSNumber) return value;

    if (value is String) {
      var f = CSSFunction.parse(value);

      if (f != null) {
        if (f is CSSCalc && !f.hasOperation) {
          var calcNumber = CSSNumber.parse(f.a);
          if (calcNumber.toString() == f.a) {
            return calcNumber;
          }
        }

        return CSSNumber.fromFunction(f);
      } else {
        return CSSNumber.parse(value);
      }
    }

    return null;
  }

  static CSSNumber? parse(String? value) {
    if (value == null) return null;

    var match = pattern.firstMatch(value);
    if (match == null) return null;

    var nStr = match.group(1);

    num? n;
    if (isInt(nStr)) {
      n = parseInt(nStr);
    } else if (isDouble(nStr)) {
      n = parseDouble(nStr);
    } else {
      return null;
    }

    return CSSNumber(n);
  }

  num? get value => _value;

  set value(num? value) {
    _value = value ?? 0;
  }

  @override
  String toString([DOMContext? domContext]) {
    return super.toStringCalc(domContext) ?? _resolveValue(domContext);
  }

  String _resolveValue(DOMContext? domContext) {
    if (_value is int) {
      return '$_value';
    } else {
      var s = '$_value';
      if (s.endsWith('.0')) {
        s = s.substring(0, s.length - 2);
      }
      return s;
    }
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CSSNumber &&
          _value == other._value &&
          function == other.function);

  @override
  int get hashCode => isFunction ? super.hashCode : _value.hashCode;
}

/// Base class for [CSS] colors.
abstract class CSSColor extends CSSValue {
  CSSColor() : super();

  static CSSColor? from(Object? color) {
    if (color == null) return null;

    if (color is List) {
      if (color.length == 3) {
        return CSSColorRGB(
          parseInt(color[0]),
          parseInt(color[1]),
          parseInt(color[2]),
        );
      } else if (color.length == 4) {
        return CSSColorRGBA(
          parseInt(color[0]),
          parseInt(color[1]),
          parseInt(color[2]),
          parseDouble(color[3]),
        );
      } else {
        return null;
      }
    } else if (color is Map) {
      var r = findKeyValue(color, ['red', 'r'], true);
      var g = findKeyValue(color, ['green', 'g'], true);
      var b = findKeyValue(color, ['blue', 'b'], true);
      var a = findKeyValue(color, ['alpha', 'a'], true);

      if (r != null && g != null && b != null) {
        if (a != null) {
          return CSSColorRGBA(
            parseInt(r),
            parseInt(g),
            parseInt(b),
            parseDouble(a),
          );
        } else {
          return CSSColorRGB(parseInt(r), parseInt(g), parseInt(b));
        }
      } else {
        return null;
      }
    }

    if (color is CSSColorRGB) {
      return color;
    } else if (color is CSSColorRGBA) {
      return color;
    } else if (color is CSSColorHEX) {
      return color;
    } else if (color is String) {
      return CSSColor.parse(color);
    }

    return null;
  }

  static CSSColor? parse(String? color) {
    if (color == null) return null;

    var cssColor = CSSColorHEX.parse(color);
    if (cssColor != null) return cssColor;

    var matchRGB = CSSColorRGB.patternRGB.firstMatch(color);
    if (matchRGB != null) {
      //var type = int.parse( match.group(1) ) ;
      var red = int.parse(matchRGB.group(2)!);
      var green = int.parse(matchRGB.group(3)!);
      var blue = int.parse(matchRGB.group(4)!);
      var alpha = parseDouble(matchRGB.group(5));

      if (alpha != null && alpha != 1) {
        return CSSColorRGBA(red, green, blue, alpha);
      } else {
        return CSSColorRGB(red, green, blue);
      }
    }

    return CSSColorName.parse(color);
  }

  bool get hasAlpha => false;

  CSSColor get inverse => asCSSColorRGB.inverse;

  String get args;

  String get argsNoAlpha;

  CSSColorRGB get asCSSColorRGB;

  CSSColorRGBA get asCSSColorRGBA;

  CSSColorHEX get asCSSColorHEX;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CSSColor && hasAlpha == other.hasAlpha && args == other.args);

  @override
  int get hashCode => args.hashCode;
}

/// A [CSSColor] in RGB.
class CSSColorRGB extends CSSColor {
  static final RegExp patternRGB = RegExp(
    r'^\s*(rgba?)\(\s*(\d+)\s*,\s*(\d+)\s*,\s*(\d+)\s*(?:,\s*(\d+(?:\.\d+)?)\s*)?\)\s*$',
    multiLine: false,
  );

  int _red;

  int _green;

  int _blue;

  CSSColorRGB(int? red, int? green, int? blue)
    : _red = _clip(red, 0, 255, 0) as int,
      _green = _clip(green, 0, 255, 0) as int,
      _blue = _clip(blue, 0, 255, 0) as int,
      super();

  static CSSColorRGB? from(Object? color) {
    if (color == null) return null;

    if (color is CSSColorRGB) {
      return color;
    } else if (color is CSSColorRGBA) {
      return color;
    } else if (color is String) {
      return CSSColorRGB.parse(color);
    }

    return null;
  }

  static CSSColorRGB? parse(String color) {
    var matchRGB = CSSColorRGB.patternRGB.firstMatch(color);
    if (matchRGB == null) return null;

    //var type = int.parse( match.group(1) ) ;
    var red = int.parse(matchRGB.group(2)!);
    var green = int.parse(matchRGB.group(3)!);
    var blue = int.parse(matchRGB.group(4)!);
    var alpha = parseDouble(matchRGB.group(5));

    if (alpha != null && alpha != 1) {
      return CSSColorRGBA(red, green, blue, alpha);
    } else {
      return CSSColorRGB(red, green, blue);
    }
  }

  int get red => _red;

  set red(int value) {
    _red = _clip(value, 0, 255, 0) as int;
  }

  int get green => _green;

  set green(int value) {
    _green = _clip(value, 0, 255, 0) as int;
  }

  int get blue => _blue;

  set blue(int value) {
    _blue = _clip(value, 0, 255, 0) as int;
  }

  @override
  CSSColorRGB get inverse {
    var r = clipNumber(255 - red, 0, 255);
    var g = clipNumber(255 - green, 0, 255);
    var b = clipNumber(255 - blue, 0, 255);
    return CSSColorRGB(r, g, b);
  }

  @override
  String get args {
    return '$_red, $_green, $_blue';
  }

  @override
  String get argsNoAlpha {
    return '$_red, $_green, $_blue';
  }

  @override
  String toString([DOMContext? domContext]) {
    return 'rgb($args)';
  }

  @override
  CSSColorRGB get asCSSColorRGB => this;

  @override
  CSSColorRGBA get asCSSColorRGBA => CSSColorRGBA(red, green, blue, 1);

  @override
  CSSColorHEX get asCSSColorHEX => CSSColorHEX.fromRGB(red, green, blue);
}

class CSSColorRGBA extends CSSColorRGB {
  double _alpha;

  CSSColorRGBA(super.red, super.green, super.blue, double? alpha)
    : _alpha = _normalizeDouble(_clip(alpha, 0.0, 1.0, 1.0) as double);

  static CSSColorRGBA? from(Object? color) =>
      CSSColorRGB.from(color) as CSSColorRGBA?;

  static CSSColorRGBA? parse(String color) =>
      CSSColorRGB.parse(color) as CSSColorRGBA?;

  double get alpha => _alpha;

  set alpha(double value) {
    _alpha = _normalizeDouble(_clip(value, 0.0, 1.0, 1.0) as double);
  }

  @override
  bool get hasAlpha => _alpha != 1;

  @override
  String get args {
    var a = _doubleToStr(_alpha);
    return '${super.args}, $a';
  }

  String get argsWithoutAlpha => super.args;

  @override
  String toString([DOMContext? domContext]) {
    if (alpha == 1) {
      return 'rgb($argsWithoutAlpha)';
    } else {
      return 'rgba($args)';
    }
  }

  @override
  CSSColorRGBA get asCSSColorRGBA => this;
}

/// A [CSSColor] in HEX (no alpha).
class CSSColorHEX extends CSSColorRGB {
  static final RegExp patternHex = RegExp(
    r'^([\da-f]{6-8})$|^\s*#([\da-f]{3,8})\s*$',
    multiLine: false,
    caseSensitive: false,
  );

  factory CSSColorHEX(String hexColor) => CSSColorHEX.parse(hexColor)!;

  factory CSSColorHEX.fromRGB(int red, int green, int blue) =>
      CSSColorHEX._(red, green, blue);

  CSSColorHEX._(super.red, super.green, super.blue);

  static CSSColorHEX? from(Object? color) {
    if (color == null) return null;

    if (color is CSSColorHEX) {
      return color;
    } else if (color is CSSColorHEXAlpha) {
      return color;
    } else if (color is String) {
      return CSSColorHEX.parse(color);
    }

    return null;
  }

  static CSSColorHEX? parse(String color) {
    var match = patternHex.firstMatch(color);
    if (match == null) return null;

    var hex = match.group(1);
    hex ??= match.group(2);

    if (hex!.length == 3) {
      var r = hex.substring(0, 1);
      var g = hex.substring(1, 2);
      var b = hex.substring(2, 3);

      var nR = _parseHex('$r$r');
      var nG = _parseHex('$g$g');
      var nB = _parseHex('$b$b');

      return CSSColorHEX._(nR, nG, nB);
    } else if (hex.length == 6) {
      var r = hex.substring(0, 2);
      var g = hex.substring(2, 4);
      var b = hex.substring(4, 6);

      var nR = _parseHex(r);
      var nG = _parseHex(g);
      var nB = _parseHex(b);

      return CSSColorHEX._(nR, nG, nB);
    } else if (hex.length == 8) {
      var r = hex.substring(0, 2);
      var g = hex.substring(2, 4);
      var b = hex.substring(4, 6);
      var a = hex.substring(6, 8);

      var nR = _parseHex(r);
      var nG = _parseHex(g);
      var nB = _parseHex(b);
      var nA = _parseHex(a);

      var alpha = nA / 255;

      return CSSColorHEXAlpha._(nR, nG, nB, alpha);
    }

    return null;
  }

  @override
  CSSColorHEX get inverse {
    var r = clipNumber(255 - red, 0, 255);
    var g = clipNumber(255 - green, 0, 255);
    var b = clipNumber(255 - blue, 0, 255);
    return CSSColorHEX._(r, g, b);
  }

  @override
  String toString([DOMContext? domContext]) {
    var r = _toHex(red);
    var g = _toHex(green);
    var b = _toHex(blue);

    return '#$r$g$b';
  }

  @override
  CSSColorRGB get asCSSColorRGB => CSSColorRGB(red, green, blue);

  @override
  CSSColorHEX get asCSSColorHEX => this;
}

/// A [CSSColor] in HEX with alpha.
class CSSColorHEXAlpha extends CSSColorHEX {
  double _alpha;

  factory CSSColorHEXAlpha(String hexColor) =>
      CSSColorHEXAlpha.parse(hexColor)!;

  CSSColorHEXAlpha._(
    int super.red,
    int super.green,
    int super.blue,
    double alpha,
  ) : _alpha = _normalizeDouble(_clip(alpha, 0.0, 1.0, 1.0) as double),
      super._();

  static CSSColorHEXAlpha? from(Object? color) =>
      CSSColorHEX.from(color) as CSSColorHEXAlpha?;

  static CSSColorHEXAlpha? parse(String color) =>
      CSSColorHEX.parse(color) as CSSColorHEXAlpha?;

  double get alpha => _alpha;

  set alpha(double value) {
    _alpha = _normalizeDouble(_clip(value, 0.0, 1.0, 1.0) as double);
  }

  @override
  bool get hasAlpha => _alpha != 1;

  @override
  String toString([DOMContext? domContext]) {
    var colorHEX = super.toString();
    if (alpha != 1) {
      var nA = Math.round(alpha * 255).toInt();
      var a = _toHex(nA);
      return '$colorHEX$a';
    } else {
      return colorHEX;
    }
  }

  @override
  CSSColorRGB get asCSSColorRGB => CSSColorRGBA(red, green, blue, alpha);

  @override
  CSSColorRGBA get asCSSColorRGBA => CSSColorRGBA(red, green, blue, alpha);
}

/// A [CSSColor] by name.
class CSSColorName extends CSSColorRGB {
  static const Map<String, String> colorsNames = {
    'transparent': '#00000000',
    'aliceblue': '#f0f8ff',
    'antiquewhite': '#faebd7',
    'aqua': '#00ffff',
    'aquamarine': '#7fffd4',
    'azure': '#f0ffff',
    'beige': '#f5f5dc',
    'bisque': '#ffe4c4',
    'black': '#000000',
    'blanchedalmond': '#ffebcd',
    'blue': '#0000ff',
    'blueviolet': '#8a2be2',
    'brown': '#a52a2a',
    'burlywood': '#deb887',
    'cadetblue': '#5f9ea0',
    'chartreuse': '#7fff00',
    'chocolate': '#d2691e',
    'coral': '#ff7f50',
    'cornflowerblue': '#6495ed',
    'cornsilk': '#fff8dc',
    'crimson': '#dc143c',
    'cyan': '#00ffff',
    'darkblue': '#00008b',
    'darkcyan': '#008b8b',
    'darkgoldenrod': '#b8860b',
    'darkgray': '#a9a9a9',
    'darkgrey': '#a9a9a9',
    'darkgreen': '#006400',
    'darkkhaki': '#bdb76b',
    'darkmagenta': '#8b008b',
    'darkolivegreen': '#556b2f',
    'darkorange': '#ff8c00',
    'darkorchid': '#9932cc',
    'darkred': '#8b0000',
    'darksalmon': '#e9967a',
    'darkseagreen': '#8fbc8f',
    'darkslateblue': '#483d8b',
    'darkslategray': '#2f4f4f',
    'darkslategrey': '#2f4f4f',
    'darkturquoise': '#00ced1',
    'darkviolet': '#9400d3',
    'deeppink': '#ff1493',
    'deepskyblue': '#00bfff',
    'dimgray': '#696969',
    'dimgrey': '#696969',
    'dodgerblue': '#1e90ff',
    'firebrick': '#b22222',
    'floralwhite': '#fffaf0',
    'forestgreen': '#228b22',
    'fuchsia': '#ff00ff',
    'gainsboro': '#dcdcdc',
    'ghostwhite': '#f8f8ff',
    'gold': '#ffd700',
    'goldenrod': '#daa520',
    'gray': '#808080',
    'grey': '#808080',
    'green': '#008000',
    'greenyellow': '#adff2f',
    'honeydew': '#f0fff0',
    'hotpink': '#ff69b4',
    'indianred': '#cd5c5c',
    'indigo': '#4b0082',
    'ivory': '#fffff0',
    'khaki': '#f0e68c',
    'lavender': '#e6e6fa',
    'lavenderblush': '#fff0f5',
    'lawngreen': '#7cfc00',
    'lemonchiffon': '#fffacd',
    'lightblue': '#add8e6',
    'lightcoral': '#f08080',
    'lightcyan': '#e0ffff',
    'lightgoldenrodyellow': '#fafad2',
    'lightgray': '#d3d3d3',
    'lightgrey': '#d3d3d3',
    'lightgreen': '#90ee90',
    'lightpink': '#ffb6c1',
    'lightsalmon': '#ffa07a',
    'lightseagreen': '#20b2aa',
    'lightskyblue': '#87cefa',
    'lightslategray': '#778899',
    'lightslategrey': '#778899',
    'lightsteelblue': '#b0c4de',
    'lightyellow': '#ffffe0',
    'lime': '#00ff00',
    'limegreen': '#32cd32',
    'linen': '#faf0e6',
    'magenta': '#ff00ff',
    'maroon': '#800000',
    'mediumaquamarine': '#66cdaa',
    'mediumblue': '#0000cd',
    'mediumorchid': '#ba55d3',
    'mediumpurple': '#9370db',
    'mediumseagreen': '#3cb371',
    'mediumslateblue': '#7b68ee',
    'mediumspringgreen': '#00fa9a',
    'mediumturquoise': '#48d1cc',
    'mediumvioletred': '#c71585',
    'midnightblue': '#191970',
    'mintcream': '#f5fffa',
    'mistyrose': '#ffe4e1',
    'moccasin': '#ffe4b5',
    'navajowhite': '#ffdead',
    'navy': '#000080',
    'oldlace': '#fdf5e6',
    'olive': '#808000',
    'olivedrab': '#6b8e23',
    'orange': '#ffa500',
    'orangered': '#ff4500',
    'orchid': '#da70d6',
    'palegoldenrod': '#eee8aa',
    'palegreen': '#98fb98',
    'paleturquoise': '#afeeee',
    'palevioletred': '#db7093',
    'papayawhip': '#ffefd5',
    'peachpuff': '#ffdab9',
    'peru': '#cd853f',
    'pink': '#ffc0cb',
    'plum': '#dda0dd',
    'powderblue': '#b0e0e6',
    'purple': '#800080',
    'rebeccapurple': '#663399',
    'red': '#ff0000',
    'rosybrown': '#bc8f8f',
    'royalblue': '#4169e1',
    'saddlebrown': '#8b4513',
    'salmon': '#fa8072',
    'sandybrown': '#f4a460',
    'seagreen': '#2e8b57',
    'seashell': '#fff5ee',
    'sienna': '#a0522d',
    'silver': '#c0c0c0',
    'skyblue': '#87ceeb',
    'slateblue': '#6a5acd',
    'slategray': '#708090',
    'slategrey': '#708090',
    'snow': '#fffafa',
    'springgreen': '#00ff7f',
    'steelblue': '#4682b4',
    'tan': '#d2b48c',
    'teal': '#008080',
    'thistle': '#d8bfd8',
    'tomato': '#ff6347',
    'turquoise': '#40e0d0',
    'violet': '#ee82ee',
    'wheat': '#f5deb3',
    'white': '#ffffff',
    'whitesmoke': '#f5f5f5',
    'yellow': '#ffff00',
    'yellowgreen': '#9acd32',
  };

  final String name;

  double? _alpha;

  factory CSSColorName(String hexColor) => CSSColorName.parse(hexColor)!;

  CSSColorName._(this.name, int red, int green, int blue, double alpha)
    : super(red, green, blue) {
    this.alpha = alpha;
  }

  static CSSColorName? from(Object? color) {
    if (color == null) return null;

    if (color is CSSColorName) {
      return color;
    } else if (color is String) {
      return CSSColorName.parse(color);
    }

    return null;
  }

  static final RegExp patternWord = RegExp(r'[a-z]{2,}');

  static CSSColorName? parse(String color) {
    color = color.trim().toLowerCase();
    if (color.isEmpty) return null;

    var hex = colorsNames[color];
    if (hex == null) return null;

    var r = hex.substring(1, 3);
    var g = hex.substring(3, 5);
    var b = hex.substring(5, 7);
    var a = hex.length > 7 ? hex.substring(7, math.min(9, hex.length)) : null;

    var nR = _parseHex(r);
    var nG = _parseHex(g);
    var nB = _parseHex(b);
    var nA = a != null ? _parseHex(a) / 255 : 1.0;

    return CSSColorName._(color, nR, nG, nB, nA);
  }

  double? get alpha => _alpha;

  set alpha(double? value) {
    _alpha = _normalizeDouble(_clip(value, 0.0, 1.0, 1.0) as double);
  }

  @override
  bool get hasAlpha => _alpha != 1;

  @override
  String toString([DOMContext? domContext]) {
    return name;
  }

  @override
  CSSColorRGBA get asCSSColorRGBA => CSSColorRGBA(red, green, blue, _alpha);
}

enum CSSBorderStyle {
  dotted,
  dashed,
  solid,
  double,
  groove,
  ridge,
  inset,
  outset,
  none,
  hidden,
}

CSSBorderStyle? parseCSSBorderStyle(String? borderStyle) {
  if (borderStyle == null) return null;

  borderStyle = borderStyle.trim().toLowerCase();

  switch (borderStyle) {
    case 'dotted':
      return CSSBorderStyle.dotted;
    case 'dashed':
      return CSSBorderStyle.dashed;
    case 'solid':
      return CSSBorderStyle.solid;
    case 'double':
      return CSSBorderStyle.double;
    case 'groove':
      return CSSBorderStyle.groove;
    case 'ridge':
      return CSSBorderStyle.ridge;
    case 'inset':
      return CSSBorderStyle.inset;
    case 'outset':
      return CSSBorderStyle.outset;
    case 'none':
      return CSSBorderStyle.none;
    case 'hidden':
      return CSSBorderStyle.hidden;
    default:
      return null;
  }
}

String? getCSSBorderStyleName(CSSBorderStyle borderStyle) {
  switch (borderStyle) {
    case CSSBorderStyle.dotted:
      return 'dotted';
    case CSSBorderStyle.dashed:
      return 'dashed';
    case CSSBorderStyle.solid:
      return 'solid';
    case CSSBorderStyle.double:
      return 'double';
    case CSSBorderStyle.groove:
      return 'groove';
    case CSSBorderStyle.ridge:
      return 'ridge';
    case CSSBorderStyle.inset:
      return 'inset';
    case CSSBorderStyle.outset:
      return 'outset';
    case CSSBorderStyle.none:
      return 'none';
    case CSSBorderStyle.hidden:
      return 'hidden';
  }
}

/// A [CSS] border value.
class CSSBorder extends CSSValue {
  static final RegExp pattern = RegExp(
    r'^\s*((?:-?\d+(?:\.\d+)?|-?\.\d+)(?:\%|\w+)?)?'
    r'\s*(dotted|dashed|solid|double|groove|ridge|inset|outset|none|hidden)'
    r'(?:\s+(rgba?\(.*?\)|\#[0-9a-f]{3,8}|\w{3,}))?\s*$',
    multiLine: false,
    caseSensitive: false,
  );

  CSSLength? size;

  CSSBorderStyle style;

  CSSColor? color;

  CSSBorder([this.size, CSSBorderStyle? style, this.color])
    : style = style ?? CSSBorderStyle.none;

  static CSSBorder? from(Object? value) {
    if (value == null) return null;

    if (value is CSSBorder) return value;

    if (value is String) return CSSBorder.parse(value);

    return null;
  }

  static CSSBorder? parse(String? value) {
    if (value == null) return null;

    var match = pattern.firstMatch(value);
    if (match == null) return null;

    var sizeStr = match.group(1);
    var styleStr = match.group(2);
    var colorStr = match.group(3);

    var size = CSSLength.parse(sizeStr);
    var style = parseCSSBorderStyle(styleStr);
    var color = CSSColor.parse(colorStr);

    return CSSBorder(size, style, color);
  }

  @override
  String toString([DOMContext? domContext]) {
    var sizeStr = size != null ? '$size ' : '';
    var borderStyleName = getCSSBorderStyleName(style);
    var colorStr = color != null ? ' $color' : '';
    return '$sizeStr$borderStyleName$colorStr';
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CSSBorder &&
          size == other.size &&
          style == other.style &&
          color == other.color);

  @override
  int get hashCode => Object.hash(size, style, color);
}

enum CSSBackgroundRepeat { repeat, repeatX, repeatY, noRepeat, space, round }

CSSBackgroundRepeat? parseCSSBackgroundRepeat(String repeat) {
  repeat = repeat.trim().toLowerCase();

  switch (repeat) {
    case 'repeat':
      return CSSBackgroundRepeat.repeat;
    case 'repeat-x':
      return CSSBackgroundRepeat.repeatX;
    case 'repeat-y':
      return CSSBackgroundRepeat.repeatY;
    case 'no-repeat':
      return CSSBackgroundRepeat.noRepeat;
    case 'space':
      return CSSBackgroundRepeat.space;
    case 'round':
      return CSSBackgroundRepeat.round;
    default:
      return null;
  }
}

String? getCSSBackgroundRepeatName(CSSBackgroundRepeat? repeat) {
  if (repeat == null) return null;

  switch (repeat) {
    case CSSBackgroundRepeat.repeat:
      return 'repeat';
    case CSSBackgroundRepeat.repeatX:
      return 'repeat-x';
    case CSSBackgroundRepeat.repeatY:
      return 'repeat-y';
    case CSSBackgroundRepeat.noRepeat:
      return 'no-repeat';
    case CSSBackgroundRepeat.space:
      return 'space';
    case CSSBackgroundRepeat.round:
      return 'round';
  }
}

enum CSSBackgroundBox { borderBox, paddingBox, contentBox }

CSSBackgroundBox? parseCSSBackgroundBox(String clip) {
  clip = clip.trim().toLowerCase();

  switch (clip) {
    case 'border-box':
      return CSSBackgroundBox.borderBox;
    case 'padding-box':
      return CSSBackgroundBox.paddingBox;
    case 'content-box':
      return CSSBackgroundBox.contentBox;
    default:
      return null;
  }
}

String? getCSSBackgroundBoxName(CSSBackgroundBox? clip) {
  if (clip == null) return null;

  switch (clip) {
    case CSSBackgroundBox.borderBox:
      return 'border-box';
    case CSSBackgroundBox.paddingBox:
      return 'padding-box';
    case CSSBackgroundBox.contentBox:
      return 'content-box';
  }
}

enum CSSBackgroundAttachment { scroll, fixed, local }

CSSBackgroundAttachment? parseCSSBackgroundAttachment(String attachment) {
  attachment = attachment.trim().toLowerCase();

  switch (attachment) {
    case 'scroll':
      return CSSBackgroundAttachment.scroll;
    case 'fixed':
      return CSSBackgroundAttachment.fixed;
    case 'local':
      return CSSBackgroundAttachment.local;
    default:
      return null;
  }
}

String? getCSSBackgroundAttachmentName(CSSBackgroundAttachment? clip) {
  if (clip == null) return null;

  switch (clip) {
    case CSSBackgroundAttachment.scroll:
      return 'scroll';
    case CSSBackgroundAttachment.fixed:
      return 'fixed';
    case CSSBackgroundAttachment.local:
      return 'local';
  }
}

RegExpDialect _regexpBackgroundDialect = RegExpDialect(
  {
    'd': r'(?:-?\d+(?:\.\d+)?|-?\.\d+)',
    'pos': r'$d(?:\%|\w+)',
    'pos_pair': r'$pos(?:\s+$pos)?',
    'color_rgba': r'(?:rgba?\(\s*\d+\s*,\s*\d+\s*,\s*\d+\s*(?:,\s*$d\s*)?\))',
    'color_hex': r'#(?:[0-9a-f]{3}|[0-9a-f]{6}|[0-9a-f]{8})',
    'color_name': '(?:${CSSColorName.colorsNames.keys.join('|')})',
    'color': r'(?:$color_rgba|$color_hex|$color_name)',
    'quote': r'''(?:"[^"]*"|'[^']*')''',
    'url': r'''(?:url\(\s*(?:$quote|[^\)]*?)\s*\))''',
    'gradient_type': r'(?:linear-gradient|radial-gradient|repeating-linear-gradient|repeating-radial-gradient)',
    // Any text, with functions like `rgb(...)` and `var(...)`. The alternatives
    // never match the same text: if they did, the time to reject an invalid
    // gradient would be exponential.
    'gradient_params': r'(?:[^\(\)]|\([^\(\)]*\))+',
    'gradient': r'(?:$gradient_type\($gradient_params\))',
    'gradient_capture': r'(?:($gradient_type)\(\s*($gradient_params)\))',
    'attachment': r'(?:scroll|fixed|local)',
    'box': r'(?:border-box|padding-box|content-box)',
    // Longest first: `repeat` would otherwise match the start of `repeat-x`.
    'repeat': r'(?:repeat-x|repeat-y|no-repeat|repeat|space|round)',
    'position':
        r'(?:(?:left|right|center)(?:\s+(?:top|center|bottom))?|$pos_pair)',
    'size': r'(?:auto|cover|contain|$pos_pair)',
    'position_size': r'$position(?:\s*/\s*$size)?',
    'position_size_capture': r'($position)(?:\s*/\s*($size))?',
    'image_prop': r'(?:$repeat|$attachment|$box(?:\s+$box)?|$position_size)',
    'image_prop_capture': r'(?:($repeat)|($attachment)|($box)(?:\s+($box))?|$position_size_capture)',
    'image_src': r'(?:$gradient|$url)',
    'image': r'(?:$image_src(?:\s+$image_prop)*)',
    'image_layers': r'$image(?:\s*,\s*$image)*',
  },
  multiLine: false,
  caseSensitive: false,
);

/// A [CSS] background gradient value.
class CSSBackgroundGradient {
  final String? type;

  final List<String> parameters;

  CSSBackgroundGradient(this.type, this.parameters);

  @override
  String toString() {
    return '$type(${parameters.join(', ')})';
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CSSBackgroundGradient &&
          type == other.type &&
          ListEquality<String>().equals(parameters, other.parameters));

  @override
  int get hashCode =>
      Object.hash(type, ListEquality<String>().hash(parameters));
}

class CSSBackgroundImage {
  static final RegExp patternURL = _regexpBackgroundDialect.getPattern(
    r'^\s*($url)((?:\s+$image_prop)+)?\s*$',
  );
  static final RegExp patternGradient = _regexpBackgroundDialect.getPattern(
    r'^\s*$gradient_capture((?:\s+$image_prop)+)?\s*$',
  );

  static final RegExp patternPropsCapture = _regexpBackgroundDialect.getPattern(
    r'(?:^\s*|\s+)$image_prop_capture',
  );

  final CSSURL? url;
  final CSSBackgroundGradient? gradient;
  final CSSBackgroundBox? origin;
  final CSSBackgroundBox? clip;
  final CSSBackgroundAttachment? attachment;
  final CSSBackgroundRepeat? repeat;
  final String? position;
  final String? size;

  CSSBackgroundImage.url(
    this.url, {
    this.origin,
    this.clip,
    this.attachment,
    this.repeat,
    this.position,
    this.size,
  }) : gradient = null;

  CSSBackgroundImage.gradient(
    this.gradient, {
    this.origin,
    this.clip,
    this.attachment,
    this.repeat,
    this.position,
    this.size,
  }) : url = null;

  static CSSBackgroundImage? from(Object? value) {
    if (value == null) return null;

    if (value is CSSBackgroundImage) return value;

    if (value is String) return CSSBackgroundImage.parse(value);

    return null;
  }

  static CSSBackgroundImage? parse(String? value) {
    if (value == null) return null;

    CSSURL? url;
    CSSBackgroundGradient? gradient;

    CSSBackgroundRepeat? repeat;
    CSSBackgroundAttachment? attachment;
    CSSBackgroundBox? origin;
    CSSBackgroundBox? clip;
    String? position;
    String? size;

    String? propsStr;

    var match = patternURL.firstMatch(value);
    if (match != null) {
      var urlStr = match.group(1);
      url = CSSURL.parse(urlStr);
      propsStr = match.group(2);
    } else {
      match = patternGradient.firstMatch(value);
      if (match != null) {
        var gradientTypeStr = match.group(1);
        var gradientParamsStr = match.group(2);
        var parameters = parseListOfStrings(
          gradientParamsStr,
          ARGUMENT_LIST_DELIMITER,
          true,
        );
        gradient = CSSBackgroundGradient(gradientTypeStr, parameters);
        propsStr = match.group(3);
      }
    }

    if (propsStr != null) {
      var propsMatches = patternPropsCapture.allMatches(propsStr);

      for (var m in propsMatches) {
        var repeatStr = m.group(1);
        var attachmentStr = m.group(2);
        var box1Str = m.group(3);
        var box2Str = m.group(4);
        var positionStr = m.group(5);
        var sizeStr = m.group(6);

        if (repeatStr != null) {
          repeat = parseCSSBackgroundRepeat(repeatStr);
        }

        if (attachmentStr != null) {
          attachment = parseCSSBackgroundAttachment(attachmentStr);
        }

        if (box1Str != null) {
          origin = parseCSSBackgroundBox(box1Str);
        }

        if (box2Str != null) {
          clip = parseCSSBackgroundBox(box2Str);
        }

        if (positionStr != null) {
          position = positionStr;
        }

        if (sizeStr != null) {
          size = sizeStr;
        }
      }
    }

    if (url != null) {
      return CSSBackgroundImage.url(
        url,
        origin: origin,
        clip: clip,
        repeat: repeat,
        attachment: attachment,
        position: position,
        size: size,
      );
    } else if (gradient != null) {
      return CSSBackgroundImage.gradient(
        gradient,
        origin: origin,
        clip: clip,
        repeat: repeat,
        attachment: attachment,
        position: position,
        size: size,
      );
    }

    return null;
  }

  @override
  String toString([DOMContext? domContext]) {
    var params = _toStringParameters(domContext);
    if (url != null) {
      var urlStr = url!.toString(domContext);
      return '$urlStr$params';
    } else if (gradient != null) {
      var gradientStr = gradient.toString();
      return '$gradientStr$params';
    } else {
      return '';
    }
  }

  String _toStringParameters(DOMContext? domContext) {
    var s = '';

    var position = this.position;

    if (position != null && position.isNotEmpty) {
      s += ' ';
      s += position;

      var size = this.size;
      if (size != null && size.isNotEmpty) {
        s += ' / ';
        s += size;
      }
    }

    if (repeat != null) {
      s += ' ';
      s += getCSSBackgroundRepeatName(repeat)!;
    }

    if (attachment != null) {
      s += ' ';
      s += getCSSBackgroundAttachmentName(attachment)!;
    }

    if (origin != null) {
      s += ' ';
      s += getCSSBackgroundBoxName(origin)!;

      if (clip != null) {
        s += ' ';
        s += getCSSBackgroundBoxName(clip)!;
      }
    }

    return s;
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CSSBackgroundImage &&
          url == other.url &&
          gradient == other.gradient &&
          origin == other.origin &&
          clip == other.clip &&
          attachment == other.attachment &&
          repeat == other.repeat &&
          position == other.position &&
          size == other.size);

  @override
  int get hashCode => Object.hash(
    url,
    gradient,
    origin,
    clip,
    attachment,
    repeat,
    position,
    size,
  );
}

/// A [CSS] background value.
class CSSBackground extends CSSValue {
  static final RegExp patternColor = _regexpBackgroundDialect.getPattern(
    r'^\s*($color)\s*$',
  );
  static final RegExp patternImage = _regexpBackgroundDialect.getPattern(
    r'^\s*($image)(?:\s+($color))?\s*$',
  );
  static final RegExp patternColorImage = _regexpBackgroundDialect.getPattern(
    r'^\s*($color)\s+($image)\s*$',
  );
  static final RegExp patternImages = _regexpBackgroundDialect.getPattern(
    r'^\s*($image_layers)(?:\s+($color))?\s*$',
  );

  static final RegExp patternImageCapture = _regexpBackgroundDialect.getPattern(
    r'(?:^\s*|\s+)($image)',
  );

  CSSColor? color;
  List<CSSBackgroundImage>? _images;

  CSSBackground.color(this.color);

  CSSBackground.image(CSSBackgroundImage image, [this.color])
    : _images = [image];

  CSSBackground.images(List<CSSBackgroundImage> images, [this.color])
    : _images = images;

  CSSBackground.url(
    CSSURL url, {
    CSSBackgroundBox? origin,
    CSSBackgroundBox? clip,
    CSSBackgroundAttachment? attachment,
    CSSBackgroundRepeat? repeat,
    String? position,
    String? size,
    this.color,
  }) : _images = [
         CSSBackgroundImage.url(
           url,
           origin: origin,
           clip: clip,
           attachment: attachment,
           repeat: repeat,
           position: position,
           size: size,
         ),
       ];

  CSSBackground.gradient(
    CSSBackgroundGradient gradient, {
    CSSBackgroundBox? origin,
    CSSBackgroundBox? clip,
    CSSBackgroundAttachment? attachment,
    CSSBackgroundRepeat? repeat,
    String? position,
    String? size,
    this.color,
  }) : _images = [
         CSSBackgroundImage.gradient(
           gradient,
           origin: origin,
           clip: clip,
           attachment: attachment,
           repeat: repeat,
           position: position,
           size: size,
         ),
       ];

  static CSSBackground? from(Object? value) {
    if (value == null) return null;

    if (value is CSSBackground) return value;

    if (value is String) return CSSBackground.parse(value);

    return null;
  }

  static CSSBackground? parse(String value) {
    var match = patternColor.firstMatch(value);
    if (match != null) {
      var colorStr = match.group(1);
      var color = CSSColor.parse(colorStr);
      return CSSBackground.color(color);
    }

    match = patternImage.firstMatch(value);
    if (match != null) {
      var imageStr = match.group(1);
      var colorStr = match.group(2);
      var color = CSSColor.parse(colorStr);

      var bgImage = CSSBackgroundImage.parse(imageStr)!;
      return CSSBackground.image(bgImage, color);
    }

    match = patternColorImage.firstMatch(value);
    if (match != null) {
      var colorStr = match.group(1);
      var color = CSSColor.parse(colorStr);
      var imageStr = match.group(2);

      var bgImage = CSSBackgroundImage.parse(imageStr)!;
      return CSSBackground.image(bgImage, color);
    }

    match = patternImages.firstMatch(value);
    if (match != null) {
      var imagesStr = match.group(1)!;
      var colorStr = match.group(2);
      var color = CSSColor.parse(colorStr);

      var matches = patternImageCapture.allMatches(imagesStr);
      var images = matches
          .map((m) => CSSBackgroundImage.parse(m.group(1))!)
          .toList();

      return CSSBackground.images(images, color);
    }

    return null;
  }

  List<CSSBackgroundImage> get images => _images!.toList();

  bool get hasImages => _images != null && _images!.isNotEmpty;

  int get imagesLength => _images != null ? _images!.length : 0;

  CSSBackgroundImage? get firstImage => hasImages ? _images![0] : null;

  CSSBackgroundImage? getImage(int idx) => hasImages ? _images![idx] : null;

  @override
  String toString([DOMContext? domContext]) {
    final hasColor = color != null;

    final images = _images;
    if (images != null && images.isNotEmpty) {
      var s = images.map((e) => e.toString(domContext)).join(', ');
      if (hasColor) {
        s += ' ';
        s += color!.toString(domContext);
      }
      return s;
    } else if (hasColor) {
      return color!.toString(domContext);
    }

    return '';
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CSSBackground &&
          color == other.color &&
          ListEquality<CSSBackgroundImage>().equals(
            _images ?? const [],
            other._images ?? const [],
          ));

  @override
  int get hashCode => Object.hash(
    color,
    ListEquality<CSSBackgroundImage>().hash(_images ?? const []),
  );
}

/// A [CSS] `url(...)` value.
class CSSURL extends CSSValue {
  static final RegExp pattern = RegExp(
    r'''^\s*url\(\s*(?:"(.*?)"|'(.*?)'|(.*?))\s*\)\s*$''',
    caseSensitive: false,
    multiLine: false,
  );

  final String? url;

  CSSURL(this.url) : super();

  static CSSURL? from(Object? url) {
    if (url == null) return null;

    if (url is CSSURL) {
      return url;
    } else if (url is String) {
      return CSSURL.parse(url);
    }

    return null;
  }

  static CSSURL? parse(String? url) {
    if (url == null) return null;
    url = url.trim();
    if (url.isEmpty) return null;

    var match = pattern.firstMatch(url);
    if (match == null) return null;

    var uri = match.group(1) ?? match.group(2) ?? match.group(3);

    return CSSURL(uri);
  }

  @override
  String toString([DOMContext? domContext]) {
    var url = _resolveValue(domContext)!;
    if (!url.contains('"')) {
      return 'url("$url")';
    } else if (!url.contains("'")) {
      return "url('$url')";
    } else {
      return 'url($url)';
    }
  }

  String? _resolveValue(DOMContext? domContext) {
    if (domContext != null && domContext.resolveCSSURL) {
      return domContext.resolveCSSURLValue(url);
    } else {
      return url;
    }
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CSSURL && runtimeType == other.runtimeType && url == other.url;

  @override
  int get hashCode => url.hashCode;
}

final RegExp _regexpCustomPropertyName = RegExp(r'--[\w-]+');

/// Converts [s] to lower case, except the names of the custom properties
/// (`--Foo`), that are case-sensitive. Used to parse the `calc(...)`,
/// `max(...)` and `min(...)` functions.
String _toLowerCaseCSS(String s) => s.splitMapJoin(
  _regexpCustomPropertyName,
  onNonMatch: (s) => s.toLowerCase(),
);

int _parseHex(String hex) => int.parse(hex, radix: 16);

String _toHex(int n) => n.toRadixString(16).padLeft(2, '0');

String _doubleToStr(double d, [int precision = 1000]) {
  return _normalizeDouble(d, precision).toString();
}

double _normalizeDouble(double d, [int precision = 1000]) {
  var n = (d * precision).toInt();
  var d2 = n / precision;
  return d2;
}

num _clip(num? n, num min, num max, [num? def]) {
  n ??= def;
  if (n! < min) return min;
  if (n > max) return max;
  return n;
}
