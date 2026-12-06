/// The widget framework: widgets, elements, state and build contexts,
/// working the way Flutter's do.
library;

import 'package:flutter_tui/src/foundation/change_notifier.dart';
import 'package:flutter_tui/src/foundation/geometry.dart';
import 'package:flutter_tui/src/foundation/key.dart';
import 'package:flutter_tui/src/rendering/object.dart';

/// Builds a widget.
typedef WidgetBuilder = Widget Function(BuildContext context);

/// Builds a widget for list item [index].
typedef IndexedWidgetBuilder = Widget Function(BuildContext context, int index);

/// Builds a widget that depends on the parent's constraints.
typedef LayoutWidgetBuilder = Widget Function(
  BuildContext context,
  BoxConstraints constraints,
);

/// A `setState` function (see `StatefulBuilder`).
typedef StateSetter = void Function(VoidCallback fn);

/// Describes part of the user interface. Widgets are cheap, immutable
/// descriptions; the framework turns them into [Element]s and render
/// objects, and keeps those between rebuilds.
abstract class Widget {
  /// Tells the framework which widget is which when a list of children
  /// changes.
  final Key? key;

  /// Lets subclasses be `const`.
  const Widget({this.key});

  /// Makes the element that holds this widget's place in the tree.
  Element createElement();

  /// Whether an element showing [oldWidget] can be updated to show
  /// [newWidget] (same type and key) instead of being rebuilt from scratch.
  static bool canUpdate(Widget oldWidget, Widget newWidget) =>
      oldWidget.runtimeType == newWidget.runtimeType &&
      oldWidget.key == newWidget.key;

  @override
  String toString() => key == null ? '$runtimeType' : '$runtimeType-$key';
}

/// A widget built entirely from its own fields.
abstract class StatelessWidget extends Widget {
  /// Lets subclasses be `const`.
  const StatelessWidget({super.key});

  @override
  StatelessElement createElement() => StatelessElement(this);

  /// Describes this part of the interface.
  Widget build(BuildContext context);
}

/// A widget with a [State] that lasts between rebuilds.
abstract class StatefulWidget extends Widget {
  /// Lets subclasses be `const`.
  const StatefulWidget({super.key});

  @override
  StatefulElement createElement() => StatefulElement(this);

  /// Makes the state object.
  State createState();
}

/// The lasting state of a [StatefulWidget]. Call [setState] to change it
/// and rebuild.
abstract class State<T extends StatefulWidget> {
  T? _widget;
  StatefulElement? _element;

  /// The current widget (it changes when the parent rebuilds).
  T get widget => _widget!;

  /// Where this state is in the tree.
  BuildContext get context => _element!;

  /// Whether this state is still in the tree.
  bool get mounted => _element != null;

  /// Called once, when the state is created.
  void initState() {}

  /// Called when the parent rebuilds with a new [widget].
  void didUpdateWidget(covariant T oldWidget) {}

  /// Called after [initState] and whenever an inherited widget this depends
  /// on changes.
  void didChangeDependencies() {}

  /// Called when the state leaves the tree for good. Dispose controllers
  /// and cancel timers and subscriptions here.
  void dispose() {}

  /// Runs [fn], then rebuilds this widget.
  void setState(VoidCallback fn) {
    assert(mounted, 'setState() called on $runtimeType after dispose().');
    fn();
    _element?.markNeedsBuild();
  }

  /// Describes this part of the interface.
  Widget build(BuildContext context);
}

/// A widget that wraps one [child] without drawing anything.
abstract class ProxyWidget extends Widget {
  /// The wrapped widget.
  final Widget child;

  /// Lets subclasses be `const`.
  const ProxyWidget({super.key, required this.child});
}

/// Shares data with every widget below it. Read it with
/// `context.dependOnInheritedWidgetOfExactType<MyWidget>()`; those widgets
/// rebuild when [updateShouldNotify] says the data changed.
abstract class InheritedWidget extends ProxyWidget {
  /// Lets subclasses be `const`.
  const InheritedWidget({super.key, required super.child});

  @override
  InheritedElement createElement() => InheritedElement(this);

  /// Whether widgets that depend on this need rebuilding.
  bool updateShouldNotify(covariant InheritedWidget oldWidget);
}

/// Gives layout hints to the render object of its child, like `Expanded`
/// does inside a `Row`.
abstract class ParentDataWidget extends ProxyWidget {
  /// Lets subclasses be `const`.
  const ParentDataWidget({super.key, required super.child});

  @override
  ParentDataElement createElement() => ParentDataElement(this);

  /// Writes the hints onto [renderObject]'s parent data.
  void applyParentData(RenderObject renderObject);
}

/// A widget with its own render object, which does the layout and
/// painting.
abstract class RenderObjectWidget extends Widget {
  /// Lets subclasses be `const`.
  const RenderObjectWidget({super.key});

  /// Makes the render object.
  RenderObject createRenderObject(BuildContext context);

  /// Copies this widget's settings onto an existing render object.
  void updateRenderObject(
    BuildContext context,
    covariant RenderObject renderObject,
  ) {}

  /// Called when the render object leaves the tree.
  void didUnmountRenderObject(covariant RenderObject renderObject) {}
}

/// A [RenderObjectWidget] with no children.
abstract class LeafRenderObjectWidget extends RenderObjectWidget {
  /// Lets subclasses be `const`.
  const LeafRenderObjectWidget({super.key});

  @override
  LeafRenderObjectElement createElement() => LeafRenderObjectElement(this);
}

/// A [RenderObjectWidget] with one child. Its render object must use
/// [RenderObjectWithChildMixin].
abstract class SingleChildRenderObjectWidget extends RenderObjectWidget {
  /// The child.
  final Widget? child;

  /// Lets subclasses be `const`.
  const SingleChildRenderObjectWidget({super.key, this.child});

  @override
  SingleChildRenderObjectElement createElement() =>
      SingleChildRenderObjectElement(this);
}

/// A [RenderObjectWidget] with a list of children. Its render object must
/// use [ContainerRenderObjectMixin].
abstract class MultiChildRenderObjectWidget extends RenderObjectWidget {
  /// The children.
  final List<Widget> children;

  /// Lets subclasses be `const`.
  const MultiChildRenderObjectWidget({super.key, this.children = const []});

  @override
  MultiChildRenderObjectElement createElement() =>
      MultiChildRenderObjectElement(this);
}

/// A key that is unique across the whole app, and gives access to its
/// widget's [State] and context from anywhere.
class GlobalKey<T extends State<StatefulWidget>> extends Key {
  static final Map<GlobalKey, Element> _registry = {};

  /// Creates a new global key.
  // ignore: prefer_const_constructors_in_immutables
  GlobalKey() : super.empty();

  Element? get _element => _registry[this];

  /// The context of the widget with this key, if it is in the tree.
  BuildContext? get currentContext => _element;

  /// The widget with this key, if it is in the tree.
  Widget? get currentWidget => _element?.widget;

  /// The state of the widget with this key, if it is in the tree.
  T? get currentState {
    final element = _element;
    if (element is StatefulElement) {
      final state = element.state;
      if (state is T) return state;
    }

    return null;
  }
}

/// Where a widget is in the tree. Passed to `build` methods, and used to
/// look up inherited data like `Theme.of(context)`.
abstract class BuildContext {
  /// The widget at this place in the tree.
  Widget get widget;

  /// Whether this place is still in the tree.
  bool get mounted;

  /// The nearest [T] above, and rebuilds this widget when it changes.
  T? dependOnInheritedWidgetOfExactType<T extends InheritedWidget>();

  /// The nearest [T] above, without depending on it.
  T? getInheritedWidgetOfExactType<T extends InheritedWidget>();

  /// The nearest widget of type [T] above.
  T? findAncestorWidgetOfExactType<T extends Widget>();

  /// The state of the nearest stateful widget of type [T] above.
  T? findAncestorStateOfType<T extends State>();

  /// The state of the furthest stateful widget of type [T] above.
  T? findRootAncestorStateOfType<T extends State>();

  /// The render object for this widget (or the first one below it).
  RenderObject? findRenderObject();

  /// The size this widget was laid out at.
  Size? get size;

  /// Calls [visitor] on each element above, nearest first, until it gives
  /// back false.
  void visitAncestorElements(bool Function(Element element) visitor);

  /// Calls [visitor] on each child element.
  void visitChildElements(void Function(Element element) visitor);
}

/// Keeps track of which elements need rebuilding.
class BuildOwner {
  /// Called when the first element in a frame becomes dirty.
  final VoidCallback? onBuildScheduled;

  final List<Element> _dirty = [];

  /// Creates a build owner.
  BuildOwner({this.onBuildScheduled});

  /// Whether anything needs rebuilding.
  bool get hasDirtyElements => _dirty.isNotEmpty;

  /// Adds [element] to the elements to rebuild.
  void scheduleBuildFor(Element element) {
    _dirty.add(element);
    onBuildScheduled?.call();
  }

  /// Rebuilds every dirty element, parents before children.
  void buildScope() {
    while (_dirty.isNotEmpty) {
      final batch = [..._dirty]..sort((a, b) => a._depth - b._depth);
      _dirty.clear();
      for (final element in batch) {
        element.rebuild();
      }
    }
  }
}

/// A widget's place in the tree. Elements outlive the widgets they show:
/// when a parent rebuilds, each element is updated to the new widget.
abstract class Element implements BuildContext {
  Widget _widget;
  Element? _parent;
  int _depth = 0;
  BuildOwner? _owner;
  bool _dirty = true;
  bool _active = false;
  Map<Type, InheritedElement> _inherited = const {};
  Set<InheritedElement>? _dependencies;

  /// Creates an element for [widget].
  Element(this._widget);

  @override
  Widget get widget => _widget;

  @override
  bool get mounted => _active;

  /// The element above this one.
  Element? get parentElement => _parent;

  /// How deep in the tree this is (the root is 0).
  int get depth => _depth;

  /// The build owner.
  BuildOwner? get owner => _owner;

  /// Whether this needs rebuilding.
  bool get dirty => _dirty;

  /// The render object for this element: its own, or its child's.
  RenderObject? get renderObject;

  /// Puts this element into the tree under [parent].
  void mount(Element? parent, [BuildOwner? owner]) {
    _parent = parent;
    _depth = parent == null ? 0 : parent._depth + 1;
    _owner = parent?._owner ?? owner;
    _active = true;
    _updateInheritance();
    final key = widget.key;
    if (key is GlobalKey) GlobalKey._registry[key] = this;
  }

  void _updateInheritance() {
    _inherited = _parent?._inherited ?? const {};
  }

  /// Switches this element to show [newWidget] (same type and key).
  void update(covariant Widget newWidget) {
    _widget = newWidget;
  }

  /// Takes this element (and everything below) out of the tree for good.
  void unmount() {
    visitChildren((child) => child.unmount());
    for (final inherited in _dependencies ?? const <InheritedElement>{}) {
      inherited._dependents.remove(this);
    }
    _dependencies = null;
    final key = widget.key;
    if (key is GlobalKey && identical(GlobalKey._registry[key], this)) {
      GlobalKey._registry.remove(key);
    }
    _active = false;
  }

  /// Calls [visitor] on each child element.
  void visitChildren(void Function(Element child) visitor) {}

  @override
  void visitChildElements(void Function(Element element) visitor) =>
      visitChildren(visitor);

  /// Updates [child] to show [newWidget], replacing it if it can't be
  /// updated, and gives back the element now in its place.
  Element? updateChild(Element? child, Widget? newWidget) {
    if (newWidget == null) {
      child?.unmount();

      return null;
    }
    if (child != null) {
      if (identical(child.widget, newWidget)) return child;
      if (Widget.canUpdate(child.widget, newWidget)) {
        child.update(newWidget);

        return child;
      }
      child.unmount();
    }

    return inflateWidget(newWidget);
  }

  /// Makes and mounts an element for [newWidget].
  Element inflateWidget(Widget newWidget) {
    final element = newWidget.createElement();
    element.mount(this);

    return element;
  }

  /// Updates a list of children, matching old and new by key, and gives
  /// back the new list of elements.
  List<Element> updateChildren(
    List<Element> oldChildren,
    List<Widget> newWidgets,
  ) {
    final result = List<Element?>.filled(newWidgets.length, null);
    var oldTop = 0;
    var newTop = 0;
    var oldBottom = oldChildren.length - 1;
    var newBottom = newWidgets.length - 1;

    while (oldTop <= oldBottom &&
        newTop <= newBottom &&
        Widget.canUpdate(oldChildren[oldTop].widget, newWidgets[newTop])) {
      result[newTop] = updateChild(oldChildren[oldTop], newWidgets[newTop]);
      oldTop++;
      newTop++;
    }
    while (oldTop <= oldBottom &&
        newTop <= newBottom &&
        Widget.canUpdate(
          oldChildren[oldBottom].widget,
          newWidgets[newBottom],
        )) {
      oldBottom--;
      newBottom--;
    }

    final keyed = <Key, Element>{};
    for (var i = oldTop; i <= oldBottom; i++) {
      final old = oldChildren[i];
      final key = old.widget.key;
      if (key != null) {
        keyed[key] = old;
      } else {
        old.unmount();
      }
    }
    for (var i = newTop; i <= newBottom; i++) {
      final widget = newWidgets[i];
      final key = widget.key;
      Element? match;
      if (key != null) {
        match = keyed.remove(key);
        if (match != null && !Widget.canUpdate(match.widget, widget)) {
          match.unmount();
          match = null;
        }
      }
      result[i] = updateChild(match, widget);
    }
    for (final leftover in keyed.values) {
      leftover.unmount();
    }

    final shift = oldBottom + 1 - (newBottom + 1);
    for (var i = newBottom + 1; i < newWidgets.length; i++) {
      result[i] = updateChild(oldChildren[i + shift], newWidgets[i]);
    }

    return result.cast<Element>();
  }

  /// Marks this element for rebuilding in the next frame.
  void markNeedsBuild() {
    if (!_active || _dirty) return;
    _dirty = true;
    _owner?.scheduleBuildFor(this);
  }

  /// Rebuilds this element if it is dirty.
  void rebuild() {
    if (!_active || !_dirty) return;
    performRebuild();
  }

  /// Does the work of [rebuild].
  void performRebuild() {
    _dirty = false;
  }

  /// Called when an inherited widget this depends on changes.
  void didChangeDependencies() => markNeedsBuild();

  @override
  T? dependOnInheritedWidgetOfExactType<T extends InheritedWidget>() {
    final ancestor = _inherited[T];
    if (ancestor == null) return null;
    (_dependencies ??= {}).add(ancestor);
    ancestor._dependents.add(this);

    return ancestor.widget as T;
  }

  @override
  T? getInheritedWidgetOfExactType<T extends InheritedWidget>() =>
      _inherited[T]?.widget as T?;

  @override
  T? findAncestorWidgetOfExactType<T extends Widget>() {
    for (var e = _parent; e != null; e = e._parent) {
      if (e.widget.runtimeType == T) return e.widget as T;
    }

    return null;
  }

  @override
  T? findAncestorStateOfType<T extends State>() {
    for (var e = _parent; e != null; e = e._parent) {
      if (e is StatefulElement && e.state is T) return e.state as T;
    }

    return null;
  }

  @override
  T? findRootAncestorStateOfType<T extends State>() {
    T? found;
    for (var e = _parent; e != null; e = e._parent) {
      if (e is StatefulElement && e.state is T) found = e.state as T;
    }

    return found;
  }

  @override
  RenderObject? findRenderObject() => renderObject;

  @override
  Size? get size => renderObject?.size;

  @override
  void visitAncestorElements(bool Function(Element element) visitor) {
    for (var e = _parent; e != null; e = e._parent) {
      if (!visitor(e)) return;
    }
  }

  @override
  String toString() => '${widget.runtimeType}Element';
}

/// An element that builds one child from code ([StatelessElement],
/// [StatefulElement], [ProxyElement]).
abstract class ComponentElement extends Element {
  Element? _child;

  /// Creates the element.
  ComponentElement(super.widget);

  /// The built child.
  Element? get child => _child;

  @override
  RenderObject? get renderObject => _child?.renderObject;

  @override
  void mount(Element? parent, [BuildOwner? owner]) {
    super.mount(parent, owner);
    firstBuild();
  }

  /// Builds for the first time.
  void firstBuild() => rebuild();

  /// Builds the child widget.
  Widget build();

  @override
  void performRebuild() {
    final built = build();
    super.performRebuild();
    _child = updateChild(_child, built);
  }

  @override
  void visitChildren(void Function(Element child) visitor) {
    final only = _child;
    if (only != null) visitor(only);
  }
}

/// The element for a [StatelessWidget].
class StatelessElement extends ComponentElement {
  /// Creates the element.
  StatelessElement(StatelessWidget super.widget);

  @override
  Widget build() => (widget as StatelessWidget).build(this);

  @override
  void update(StatelessWidget newWidget) {
    super.update(newWidget);
    _dirty = true;
    rebuild();
  }
}

/// The element for a [StatefulWidget]; it owns the [State].
class StatefulElement extends ComponentElement {
  /// The state.
  final State state;
  bool _dependenciesChanged = false;

  /// Creates the element and its state.
  StatefulElement(StatefulWidget widget)
    : state = widget.createState(),
      super(widget) {
    state
      .._element = this
      .._widget = widget;
  }

  @override
  Widget build() => state.build(this);

  @override
  void firstBuild() {
    state
      ..initState()
      ..didChangeDependencies();
    super.firstBuild();
  }

  @override
  void performRebuild() {
    if (_dependenciesChanged) {
      _dependenciesChanged = false;
      state.didChangeDependencies();
    }
    super.performRebuild();
  }

  @override
  void update(StatefulWidget newWidget) {
    final old = state._widget!;
    super.update(newWidget);
    state._widget = newWidget;
    state.didUpdateWidget(old);
    _dirty = true;
    rebuild();
  }

  @override
  void didChangeDependencies() {
    _dependenciesChanged = true;
    super.didChangeDependencies();
  }

  @override
  void unmount() {
    super.unmount();
    state
      ..dispose()
      .._element = null;
  }
}

/// The element for a [ProxyWidget].
class ProxyElement extends ComponentElement {
  /// Creates the element.
  ProxyElement(ProxyWidget super.widget);

  @override
  Widget build() => (widget as ProxyWidget).child;

  @override
  void update(ProxyWidget newWidget) {
    final old = widget as ProxyWidget;
    super.update(newWidget);
    updated(old);
    _dirty = true;
    rebuild();
  }

  /// Called after the widget changes, before rebuilding.
  void updated(covariant ProxyWidget oldWidget) {}
}

/// The element for an [InheritedWidget]; it remembers who depends on it.
class InheritedElement extends ProxyElement {
  final Set<Element> _dependents = {};

  /// Creates the element.
  InheritedElement(InheritedWidget super.widget);

  @override
  void _updateInheritance() {
    _inherited = {...?_parent?._inherited, widget.runtimeType: this};
  }

  @override
  void updated(InheritedWidget oldWidget) {
    if ((widget as InheritedWidget).updateShouldNotify(oldWidget)) {
      for (final dependent in [..._dependents]) {
        dependent.didChangeDependencies();
      }
    }
  }
}

/// The element for a [ParentDataWidget].
class ParentDataElement extends ProxyElement {
  /// Creates the element.
  ParentDataElement(ParentDataWidget super.widget);
}

/// An element with its own render object.
abstract class RenderObjectElement extends Element {
  late RenderObject _renderObject;

  /// Creates the element.
  RenderObjectElement(RenderObjectWidget super.widget);

  @override
  RenderObject get renderObject => _renderObject;

  @override
  void mount(Element? parent, [BuildOwner? owner]) {
    super.mount(parent, owner);
    _renderObject = (widget as RenderObjectWidget).createRenderObject(this);
    _dirty = false;
  }

  @override
  void update(RenderObjectWidget newWidget) {
    super.update(newWidget);
    newWidget.updateRenderObject(this, _renderObject);
    _renderObject.markNeedsLayout();
  }

  @override
  void performRebuild() {
    (widget as RenderObjectWidget).updateRenderObject(this, _renderObject);
    super.performRebuild();
  }

  @override
  void unmount() {
    super.unmount();
    (widget as RenderObjectWidget).didUnmountRenderObject(_renderObject);
  }

  /// Hands this render object its children's render objects, and applies
  /// any [ParentDataWidget]s between them.
  void syncRenderChildren();

  /// The render object below [child], and the parent data widgets on the
  /// way down to it.
  static (RenderObject?, List<ParentDataWidget>) _descend(Element? child) {
    final hints = <ParentDataWidget>[];
    var e = child;
    while (e != null && e is! RenderObjectElement) {
      final w = e.widget;
      if (w is ParentDataWidget) hints.add(w);
      e = e is ComponentElement ? e._child : null;
    }

    return (e?.renderObject, hints);
  }
}

/// The element for a [LeafRenderObjectWidget].
class LeafRenderObjectElement extends RenderObjectElement {
  /// Creates the element.
  LeafRenderObjectElement(LeafRenderObjectWidget super.widget);

  @override
  void syncRenderChildren() {}
}

/// The element for a [SingleChildRenderObjectWidget].
class SingleChildRenderObjectElement extends RenderObjectElement {
  Element? _child;

  /// Creates the element.
  SingleChildRenderObjectElement(SingleChildRenderObjectWidget super.widget);

  @override
  void mount(Element? parent, [BuildOwner? owner]) {
    super.mount(parent, owner);
    _child = updateChild(null, (widget as SingleChildRenderObjectWidget).child);
  }

  @override
  void update(SingleChildRenderObjectWidget newWidget) {
    super.update(newWidget);
    _child = updateChild(_child, newWidget.child);
  }

  @override
  void visitChildren(void Function(Element child) visitor) {
    final only = _child;
    if (only != null) visitor(only);
  }

  @override
  void syncRenderChildren() {
    final holder = renderObject as RenderObjectWithChildMixin;
    final (child, hints) = RenderObjectElement._descend(_child);
    holder.child = child;
    if (child != null) {
      for (final hint in hints) {
        hint.applyParentData(child);
      }
    }
  }
}

/// The element for a [MultiChildRenderObjectWidget].
class MultiChildRenderObjectElement extends RenderObjectElement {
  List<Element> _children = const [];

  /// Creates the element.
  MultiChildRenderObjectElement(MultiChildRenderObjectWidget super.widget);

  @override
  void mount(Element? parent, [BuildOwner? owner]) {
    super.mount(parent, owner);
    _children = [
      for (final child in (widget as MultiChildRenderObjectWidget).children)
        inflateWidget(child),
    ];
  }

  @override
  void update(MultiChildRenderObjectWidget newWidget) {
    super.update(newWidget);
    _children = updateChildren(_children, newWidget.children);
  }

  @override
  void visitChildren(void Function(Element child) visitor) {
    _children.forEach(visitor);
  }

  @override
  void syncRenderChildren() {
    final holder = renderObject as ContainerRenderObjectMixin;
    final found = <(RenderObject, List<ParentDataWidget>)>[];
    for (final child in _children) {
      final (render, hints) = RenderObjectElement._descend(child);
      if (render != null) found.add((render, hints));
    }
    holder.children = [for (final (render, _) in found) render];
    for (final (render, hints) in found) {
      for (final hint in hints) {
        hint.applyParentData(render);
      }
    }
  }
}

/// Connects every render object to its children's, following the element
/// tree. Run after building and before layout.
void syncRenderTree(Element element) {
  if (element is RenderObjectElement) element.syncRenderChildren();
  element.visitChildren(syncRenderTree);
}

/// Builds its child during layout, when the parent's constraints are
/// known. Useful for responsive layouts.
///
/// ```dart
/// LayoutBuilder(builder: (context, constraints) =>
///     constraints.maxWidth > 100 ? const WideLayout() : const NarrowLayout())
/// ```
class LayoutBuilder extends RenderObjectWidget {
  /// Builds the child from the constraints.
  final LayoutWidgetBuilder builder;

  /// Creates a layout builder.
  const LayoutBuilder({super.key, required this.builder});

  @override
  RenderObjectElement createElement() => _LayoutBuilderElement(this);

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderLayoutBuilder();
}

class _RenderLayoutBuilder extends RenderBox with RenderObjectWithChildMixin {
  void Function(BoxConstraints constraints)? callback;

  @override
  void performLayout() {
    callback?.call(constraints);
    final only = child;
    if (only == null) {
      size = constraints.smallest;

      return;
    }
    only.layout(constraints);
    size = only.size;
  }
}

class _LayoutBuilderElement extends RenderObjectElement {
  Element? _child;
  BoxConstraints? _built;
  bool _needsBuild = true;

  _LayoutBuilderElement(LayoutBuilder super.widget);

  @override
  void mount(Element? parent, [BuildOwner? owner]) {
    super.mount(parent, owner);
    (renderObject as _RenderLayoutBuilder).callback = _layout;
  }

  @override
  void update(LayoutBuilder newWidget) {
    super.update(newWidget);
    _needsBuild = true;
  }

  @override
  void markNeedsBuild() {
    _needsBuild = true;
    renderObject.markNeedsLayout();
  }

  void _layout(BoxConstraints constraints) {
    if (!_needsBuild && constraints == _built) return;
    _needsBuild = false;
    _built = constraints;
    final built = (widget as LayoutBuilder).builder(this, constraints);
    _child = updateChild(_child, built);
    syncRenderTree(this);
  }

  @override
  void visitChildren(void Function(Element child) visitor) {
    final only = _child;
    if (only != null) visitor(only);
  }

  @override
  void syncRenderChildren() {
    final (child, hints) = RenderObjectElement._descend(_child);
    (renderObject as _RenderLayoutBuilder).child = child;
    if (child != null) {
      for (final hint in hints) {
        hint.applyParentData(child);
      }
    }
  }

  @override
  void unmount() {
    (renderObject as _RenderLayoutBuilder).callback = null;
    super.unmount();
  }
}
