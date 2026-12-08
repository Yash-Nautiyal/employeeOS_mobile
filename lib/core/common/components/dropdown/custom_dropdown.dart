import 'package:dropdown_button2/dropdown_button2.dart';
import 'package:flutter/material.dart';

class CustomDropdown extends StatefulWidget {
  final dynamic value;
  final ThemeData theme;
  final Function onChange;
  final String label;
  final List<DropdownMenuItem> items;
  final DropdownButtonBuilder? selectedItemBuilder;
  final bool isSearchable;
  final FormFieldValidator<dynamic>? validator;

  /// Text the search matches against; defaults to `value.toString()`.
  final String Function(dynamic value)? searchText;

  /// Shown under the search field when the query matches nothing.
  final String Function(String query)? noMatchText;
  const CustomDropdown({
    super.key,
    this.value,
    required this.theme,
    required this.onChange,
    required this.label,
    required this.items,
    this.selectedItemBuilder,
    this.isSearchable = false,
    this.validator,
    this.searchText,
    this.noMatchText,
  });

  @override
  State<CustomDropdown> createState() => _CustomDropdownState();
}

class _CustomDropdownState extends State<CustomDropdown> {
  final TextEditingController _searchController = TextEditingController();

  bool _matches(DropdownMenuItem item, String query) {
    final value = item.value;
    if (value == null) return false;
    final text = widget.searchText?.call(value) ?? '$value';
    return text.toLowerCase().contains(query.toLowerCase());
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return DropdownButtonFormField2(
      isExpanded: true,
      value: widget.value,
      validator: widget.validator,
      enableFeedback: true,
      alignment: AlignmentDirectional.centerStart,
      decoration: InputDecoration(
        isDense: true,
        labelText: widget.label,
        labelStyle: widget.theme.textTheme.bodyMedium,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
        ),
      ),
      style: widget.theme.textTheme.bodyMedium?.copyWith(
        fontWeight: FontWeight.w600,
        color: widget.theme.colorScheme.tertiary,
      ),
      dropdownStyleData: DropdownStyleData(
        maxHeight: 230,
        elevation: 8,
        useSafeArea: true,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          gradient: LinearGradient(
            colors: [
              Theme.of(context).brightness == Brightness.dark
                  ? const Color.fromRGBO(84, 47, 45, 1)
                  : const Color.fromRGBO(253, 239, 226, 0.9),
              Theme.of(context).brightness == Brightness.dark
                  ? const Color.fromARGB(255, 27, 31, 37)
                  : const Color.fromRGBO(251, 251, 251, 0.9),
              Theme.of(context).brightness == Brightness.dark
                  ? const Color.fromARGB(255, 25, 29, 37)
                  : const Color.fromRGBO(251, 251, 251, 0.9),
              Theme.of(context).brightness == Brightness.dark
                  ? const Color.fromARGB(255, 37, 59, 67)
                  : const Color.fromRGBO(224, 255, 255, 0.9),
            ],
            stops: widget.theme.brightness == Brightness.dark
                ? [0.0, .17, .87, .99]
                : [0.05, 0.3, .7, 0.99],
            begin: Alignment.bottomLeft,
            end: Alignment.topRight,
          ),
        ),
      ),
      items: widget.items,
      selectedItemBuilder: widget.selectedItemBuilder,
      dropdownSearchData: widget.isSearchable
          ? DropdownSearchData(
              searchController: _searchController,
              searchInnerWidgetHeight: 50,
              searchInnerWidget: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8.0, vertical: 6.0),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  TextField(
                    controller: _searchController,
                    autocorrect: false,
                    decoration: InputDecoration(
                      isDense: true,
                      hintText: 'Search...',
                      prefixIcon: const Icon(Icons.search, size: 20),
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8)),
                      contentPadding: const EdgeInsets.symmetric(
                          vertical: 10, horizontal: 8),
                    ),
                  ),
                  if (widget.noMatchText != null)
                    ValueListenableBuilder(
                      valueListenable: _searchController,
                      builder: (context, search, _) {
                        final q = search.text.trim();
                        if (q.isEmpty ||
                            widget.items.any((i) => _matches(i, q))) {
                          return const SizedBox.shrink();
                        }
                        return Padding(
                          padding: const EdgeInsets.only(top: 12, bottom: 4),
                          child: Text(
                            widget.noMatchText!(q),
                            style: widget.theme.textTheme.bodyMedium
                                ?.copyWith(color: widget.theme.disabledColor),
                          ),
                        );
                      },
                    ),
                ]),
              ),
              searchMatchFn: (item, query) => _matches(item, query),
            )
          : null,
      // Start each open with an empty search.
      onMenuStateChange: (isOpen) {
        if (!isOpen && mounted) _searchController.clear();
      },
      onChanged: (value) {
        if (value != null) widget.onChange(value);
      },
    );
  }
}
