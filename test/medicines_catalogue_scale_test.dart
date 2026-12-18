import 'dart:io';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ilarclinic/doctor/providers/doctor_providers.dart';

void main() {
  group('Expanded Medicine Catalogue Scale & Lookup Tests', () {
    test('Asset catalogue contains >= 23,600 medicines, >= 7,000 generics and >= 23,500 brands across Common, Ortho & Gynae', () async {
      final file = File('assets/data/medicines_catalogue.json');
      expect(await file.exists(), isTrue);

      final rawJson = await file.readAsString();
      final meds = parseMedicinesCatalogueJson(rawJson);

      expect(meds.length, greaterThanOrEqualTo(23600));

      final uniqueGenerics = <String>{};
      final uniqueBrands = <String>{};
      int orthoCount = 0;
      int gynaeCount = 0;
      int generalCount = 0;

      for (final m in meds) {
        final g = m.genericName.trim().toLowerCase();
        final b = m.brandName.trim().toLowerCase();
        expect(g, isNotEmpty);
        expect(b, isNotEmpty);
        uniqueGenerics.add(g);
        uniqueBrands.add(b);

        if (m.specialty == 'ortho') orthoCount++;
        if (m.specialty == 'gynae') gynaeCount++;
        if (m.specialty == 'general') generalCount++;
      }

      expect(uniqueGenerics.length, greaterThanOrEqualTo(7000));
      expect(uniqueBrands.length, greaterThanOrEqualTo(23500));
      expect(orthoCount, greaterThanOrEqualTo(2000));
      expect(gynaeCount, greaterThanOrEqualTo(1800));
      expect(generalCount, greaterThanOrEqualTo(15000));
    });

    test('Generic-to-Brand lookup, hyphen-tolerant search, and fast bounded search work across 24,000+ medicines', () async {
      final rawJson = await File('assets/data/medicines_catalogue.json').readAsString();
      final meds = parseMedicinesCatalogueJson(rawJson);

      final container = ProviderContainer(
        overrides: [
          medicinesCatalogueAsyncProvider.overrideWith((ref) async => meds),
          medicinesStreamProvider.overrideWith((ref) => Stream.value(const [])),
        ],
      );
      addTearDown(container.dispose);

      await container.read(medicinesCatalogueAsyncProvider.future);
      final genericMap = container.read(genericToBrandsMapProvider);
      final brandNames = container.read(allMedicineBrandNamesProvider);
      final genericNames = container.read(allMedicineGenericNamesProvider);

      expect(brandNames.length, greaterThanOrEqualTo(23500));
      expect(genericNames.length, greaterThanOrEqualTo(7000));

      // Bidirectional generic -> brands verification
      final acecloBrands = genericMap['aceclofenac + paracetamol'] ?? [];
      expect(acecloBrands, isNotEmpty);
      expect(
        acecloBrands.any((m) => m.brandName.toLowerCase().contains('zerodol')),
        isTrue,
      );

      // Verify top Indian brands across Common, Ortho & Gynae are searchable
      final allMeds = container.read(allMedicinesWithCatalogueProvider);
      final brandLowerSet = allMeds.map((m) => m.brandName.toLowerCase()).toList();
      for (final expectedBrand in [
        'azithral',
        'azee',
        'augmentin 625',
        'clavam',
        'pan-d',
        'zerodol',
        'duphaston',
        'susten',
        'dolo',
        'calpol',
        'nucoxia',
        'hifenac',
      ]) {
        expect(
          brandLowerSet.any((b) => b.contains(expectedBrand)),
          isTrue,
          reason: 'Expected Indian brand "$expectedBrand" to be searchable',
        );
      }

      // Hyphen/space-tolerant matching checks
      expect(
        medicineTextMatches('pan-d capsule pr', 'pan d', prefixOnly: true),
        isTrue,
      );
      expect(
        medicineTextMatches('zerodol-p tablet', 'zerodol p', prefixOnly: true),
        isTrue,
      );

      // Fast bounded search latency test across 24,450+ records
      final sw = Stopwatch()..start();
      const q = 'progesterone';
      final results = <String>[];
      for (final m in meds) {
        if (medicineTextMatches(m.brandName.toLowerCase(), q, prefixOnly: false) ||
            medicineTextMatches(m.genericName.toLowerCase(), q, prefixOnly: false)) {
          results.add(m.brandName);
          if (results.length >= 25) break;
        }
      }
      sw.stop();

      expect(results, isNotEmpty);
      expect(sw.elapsedMilliseconds, lessThan(100));
    });
  });
}
