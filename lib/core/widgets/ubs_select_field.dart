import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';

/// Modelo descritivo de cada Unidade Básica de Saúde (UBS / USF) de Imperatriz - MA
/// mapeada a partir da rede oficial da SEMUS Imperatriz e do CNES / DataSUS.
class ImperatrizUbsInfo {
  const ImperatrizUbsInfo({
    required this.name,
    required this.location,
  });

  final String name;
  final String location;
}

/// Catálogo completo das UBS e USF de Imperatriz - MA (Zona Urbana e Zona Rural).
const List<ImperatrizUbsInfo> kImperatrizUbsCatalog = <ImperatrizUbsInfo>[
  // Zona Urbana
  ImperatrizUbsInfo(name: 'UBS Centro', location: 'Centro'),
  ImperatrizUbsInfo(name: 'UBS Ayrton Senna', location: 'Bairro Ayrton Senna'),
  ImperatrizUbsInfo(name: 'UBS Bacuri', location: 'Bairro Bacuri'),
  ImperatrizUbsInfo(name: 'UBS Beira Rio', location: 'Bairro Beira Rio'),
  ImperatrizUbsInfo(name: 'UBS Boca da Mata', location: 'Bairro Boca da Mata'),
  ImperatrizUbsInfo(name: 'UBS Bom Jesus', location: 'Bairro Bom Jesus'),
  ImperatrizUbsInfo(
    name: 'UBS Bom Sucesso',
    location: 'Vila Mariana / Bom Sucesso',
  ),
  ImperatrizUbsInfo(name: 'UBS Caema', location: 'Bairro Caema'),
  ImperatrizUbsInfo(
    name: 'UBS Cafeteira (Maria das Graças Viana)',
    location: 'Av. Liberdade — Vila Cafeteira',
  ),
  ImperatrizUbsInfo(name: 'UBS Camaçari', location: 'Bairro Camaçari'),
  ImperatrizUbsInfo(
    name: 'UBS Conjunto Vitória (Osmarina Noleto)',
    location: 'Conjunto Vitória / Vila Vitória',
  ),
  ImperatrizUbsInfo(
    name: 'UBS Dr. Milton Lopes do Nascimento',
    location: 'Bairro Bacuri',
  ),
  ImperatrizUbsInfo(name: 'UBS Frei Tadeu', location: 'Bairro Frei Tadeu'),
  ImperatrizUbsInfo(
    name: 'UBS Itamar Guará',
    location: 'Conjunto Itamar Guará',
  ),
  ImperatrizUbsInfo(name: 'UBS Juçara', location: 'Bairro Juçara'),
  ImperatrizUbsInfo(
    name: 'UBS Nova Imperatriz',
    location: 'Bairro Nova Imperatriz',
  ),
  ImperatrizUbsInfo(name: 'UBS Ouro Verde', location: 'Bairro Ouro Verde'),
  ImperatrizUbsInfo(
    name: 'UBS Parque Alvorada e Vilinha (Maria Aragão)',
    location: 'Vilinha / Parque Alvorada',
  ),
  ImperatrizUbsInfo(
    name: 'UBS Parque Amazonas',
    location: 'Parque Amazonas / Parque das Palmeiras',
  ),
  ImperatrizUbsInfo(
    name: 'UBS Parque Anhanguera',
    location: 'Parque Anhanguera',
  ),
  ImperatrizUbsInfo(
    name: 'UBS Parque do Buriti (Ana Daves Neta)',
    location: 'Parque do Buriti',
  ),
  ImperatrizUbsInfo(name: 'UBS Parque Sanharol', location: 'Parque Sanharol'),
  ImperatrizUbsInfo(name: 'UBS Planalto', location: 'Bairro Planalto'),
  ImperatrizUbsInfo(name: 'UBS Santa Inês', location: 'Bairro Santa Inês'),
  ImperatrizUbsInfo(name: 'UBS Santa Lúcia', location: 'Bairro Santa Lúcia'),
  ImperatrizUbsInfo(name: 'UBS Santa Rita', location: 'Bairro Santa Rita'),
  ImperatrizUbsInfo(name: 'UBS São José', location: 'Bairro São José'),
  ImperatrizUbsInfo(name: 'UBS São Salvador', location: 'Bairro São Salvador'),
  ImperatrizUbsInfo(
    name: 'UBS Sebastião Régis (José Wanderley)',
    location: 'Bairro Sebastião Régis',
  ),
  ImperatrizUbsInfo(
    name: 'UBS Três Poderes',
    location: 'Rua Sergipe — Bairro Três Poderes',
  ),
  ImperatrizUbsInfo(name: 'UBS Vila Conceição', location: 'Vila Conceição'),
  ImperatrizUbsInfo(name: 'UBS Vila Davi II', location: 'Vila Davi II'),
  ImperatrizUbsInfo(name: 'UBS Vila Fiquene', location: 'Vila Fiquene'),
  ImperatrizUbsInfo(
    name: 'UBS Vila Lobão',
    location: 'Rua Antônio de Miranda — Vila Lobão',
  ),
  ImperatrizUbsInfo(name: 'UBS Vila Macedo', location: 'Vila Macedo'),
  ImperatrizUbsInfo(name: 'UBS Vila Nova', location: 'Vila Nova'),
  ImperatrizUbsInfo(
    name: 'UBS Vila Redenção II',
    location: 'Rua Sálvio Dino — Vila Redenção',
  ),
  // Zona Rural e Povoados
  ImperatrizUbsInfo(
    name: 'UBS Centro Novo (Zona Rural)',
    location: 'Povoado Centro Novo',
  ),
  ImperatrizUbsInfo(
    name: 'UBS Coquelândia (Zona Rural)',
    location: 'Povoado Coquelândia',
  ),
  ImperatrizUbsInfo(
    name: 'UBS Lagoa Verde (Zona Rural)',
    location: 'Distrito de Lagoa Verde',
  ),
  ImperatrizUbsInfo(
    name: "UBS Olho d'Água dos Martins (Zona Rural)",
    location: "Povoado Olho d'Água dos Martins",
  ),
  ImperatrizUbsInfo(
    name: 'UBS Petrolina (Zona Rural)',
    location: 'Povoado Petrolina',
  ),
];

/// Lista simples com os nomes de todas as UBS de Imperatriz - MA.
final List<String> kDefaultUbsUnits = List<String>.unmodifiable(
  kImperatrizUbsCatalog.map((u) => u.name),
);

/// Componente `Local` (seletor pesquisável de UBS de Imperatriz - MA) do Design System.
class UbsSelectField extends StatelessWidget {
  const UbsSelectField({
    super.key,
    required this.selectedUbs,
    required this.onChanged,
    this.label = 'Unidade de Saúde (UBS)',
    this.units,
  });

  final String selectedUbs;
  final ValueChanged<String> onChanged;
  final String label;
  final List<String>? units;

  Future<void> _openPicker(
    BuildContext context,
    List<ImperatrizUbsInfo> entries,
    String currentValue,
  ) async {
    final chosen = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.branco,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => _UbsPickerBottomSheet(
        entries: entries,
        selectedUbs: currentValue,
      ),
    );
    if (chosen != null && chosen != selectedUbs) {
      onChanged(chosen);
    }
  }

  @override
  Widget build(BuildContext context) {
    final baseList = units != null
        ? units!
              .map(
                (name) => kImperatrizUbsCatalog.firstWhere(
                  (c) => c.name == name,
                  orElse: () => ImperatrizUbsInfo(
                    name: name,
                    location: 'Imperatriz - MA',
                  ),
                ),
              )
              .toList()
        : kImperatrizUbsCatalog;

    final effectiveEntries = <ImperatrizUbsInfo>[
      if (selectedUbs.trim().isNotEmpty &&
          !baseList.any((e) => e.name == selectedUbs))
        ImperatrizUbsInfo(
          name: selectedUbs,
          location: 'Unidade vinculada ao perfil',
        ),
      ...baseList,
    ];

    final currentValue = effectiveEntries.any((e) => e.name == selectedUbs)
        ? selectedUbs
        : effectiveEntries.first.name;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: AppTextStyles.bodyMedium.copyWith(color: AppColors.azulUbs),
        ),
        const SizedBox(height: 5),
        Material(
          color: AppColors.branco,
          borderRadius: BorderRadius.circular(10),
          child: InkWell(
            key: const Key('ubs_select_tap'),
            borderRadius: BorderRadius.circular(10),
            onTap: () => _openPicker(context, effectiveEntries, currentValue),
            child: Container(
              height: 46,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.azulClaro, width: 1),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      currentValue,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.bodyMedium,
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Icon(
                    Icons.keyboard_arrow_down_rounded,
                    color: AppColors.azulUbs,
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _UbsPickerBottomSheet extends StatefulWidget {
  const _UbsPickerBottomSheet({
    required this.entries,
    required this.selectedUbs,
  });

  final List<ImperatrizUbsInfo> entries;
  final String selectedUbs;

  @override
  State<_UbsPickerBottomSheet> createState() => _UbsPickerBottomSheetState();
}

class _UbsPickerBottomSheetState extends State<_UbsPickerBottomSheet> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  static String _normalize(String input) {
    return input
        .toLowerCase()
        .replaceAll('á', 'a')
        .replaceAll('à', 'a')
        .replaceAll('ã', 'a')
        .replaceAll('â', 'a')
        .replaceAll('é', 'e')
        .replaceAll('ê', 'e')
        .replaceAll('í', 'i')
        .replaceAll('ó', 'o')
        .replaceAll('ô', 'o')
        .replaceAll('õ', 'o')
        .replaceAll('ú', 'u')
        .replaceAll('ç', 'c');
  }

  @override
  Widget build(BuildContext context) {
    final normQuery = _normalize(_query.trim());
    final filtered = normQuery.isEmpty
        ? widget.entries
        : widget.entries.where((e) {
            return _normalize(e.name).contains(normQuery) ||
                _normalize(e.location).contains(normQuery);
          }).toList();

    final maxHeight = MediaQuery.sizeOf(context).height * 0.75;

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxHeight),
        child: Padding(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 14,
            bottom: MediaQuery.viewInsetsOf(context).bottom + 12,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.azulClaro.withValues(alpha: 0.6),
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              const Text(
                'Selecionar UBS — Imperatriz (MA)',
                style: AppTextStyles.sectionTitle,
              ),
              const SizedBox(height: 2),
              Text(
                '${widget.entries.length} Unidades Básicas de Saúde disponíveis (SEMUS / CNES)',
                style: AppTextStyles.caption,
              ),
              const SizedBox(height: 12),
              Container(
                decoration: BoxDecoration(
                  color: AppColors.cinzaClaro,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.azulClaro),
                ),
                child: TextField(
                  key: const Key('ubs_search_input'),
                  controller: _searchController,
                  onChanged: (value) => setState(() => _query = value),
                  textAlignVertical: TextAlignVertical.center,
                  maxLines: 1,
                  style: AppTextStyles.bodyMedium,
                  decoration: InputDecoration(
                    prefixIcon: const Icon(
                      Icons.search_rounded,
                      color: AppColors.azulUbs,
                      size: 20,
                    ),
                    prefixIconConstraints: const BoxConstraints(
                      minWidth: 42,
                      minHeight: 44,
                    ),
                    hintText: 'Buscar UBS ou bairro em Imperatriz...',
                    hintStyle: AppTextStyles.bodyRegular.copyWith(
                      color: AppColors.cinzaEscuro.withValues(alpha: 0.45),
                    ),
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 11,
                    ),
                    border: InputBorder.none,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Flexible(
                child: filtered.isEmpty
                    ? Padding(
                        padding: const EdgeInsets.symmetric(vertical: 24),
                        child: Center(
                          child: Text(
                            'Nenhuma UBS encontrada para "$_query".',
                            style: AppTextStyles.bodyRegular,
                          ),
                        ),
                      )
                    : ListView.separated(
                        shrinkWrap: true,
                        itemCount: filtered.length,
                        separatorBuilder: (_, _) => const Divider(height: 1),
                        itemBuilder: (itemContext, index) {
                          final item = filtered[index];
                          final isSelected = item.name == widget.selectedUbs;
                          return ListTile(
                            dense: true,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            leading: Icon(
                              Icons.local_hospital_rounded,
                              size: 20,
                              color: isSelected
                                  ? AppColors.verdeSaude
                                  : AppColors.azulUbs,
                            ),
                            title: Text(
                              item.name,
                              style: AppTextStyles.bodyMedium.copyWith(
                                fontWeight: isSelected
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                                color: isSelected
                                    ? AppColors.azulUbs
                                    : AppColors.cinzaEscuro,
                              ),
                            ),
                            subtitle: Text(
                              item.location,
                              style: AppTextStyles.caption,
                            ),
                            trailing: isSelected
                                ? const Icon(
                                    Icons.check_circle_rounded,
                                    color: AppColors.verdeSaude,
                                    size: 20,
                                  )
                                : null,
                            onTap: () => Navigator.of(context).pop(item.name),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
