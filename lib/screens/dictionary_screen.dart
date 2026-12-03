import 'package:flutter/material.dart';

// ==================================================================
// KAMUS SAMPAH (dibuka dari menu Belajar)
// ==================================================================

const Color _ink = Color(0xFF18221C);
const Color _muted = Color(0xFF75837B);
const Color _line = Color(0xFFE9EEEA);
const Color _green = Color(0xFF2E9E5B);
const Color _mint = Color(0xFFE6F4EB);
const Color _bg = Color(0xFFF6F9F7);

class DictionaryTerm {
  final String term;
  final String category;
  final String meaning;
  final String example;

  const DictionaryTerm(this.term, this.category, this.meaning, this.example);
}

const List<String> _categories = ['Semua', 'Jenis Sampah', 'Proses', 'Istilah'];

const List<DictionaryTerm> _terms = [
  DictionaryTerm(
    'Sampah Organik',
    'Jenis Sampah',
    'Sampah yang berasal dari makhluk hidup dan bisa terurai secara alami.',
    'Sisa makanan, kulit buah, daun kering.',
  ),
  DictionaryTerm(
    'Sampah Anorganik',
    'Jenis Sampah',
    'Sampah yang sulit terurai secara alami, tetapi banyak yang bisa didaur ulang.',
    'Botol plastik, kaleng, kaca, kertas.',
  ),
  DictionaryTerm(
    'Sampah B3',
    'Jenis Sampah',
    'Sampah Bahan Berbahaya dan Beracun yang bisa mencemari lingkungan dan membahayakan kesehatan.',
    'Baterai bekas, lampu neon, obat kedaluwarsa.',
  ),
  DictionaryTerm(
    'Sampah Residu',
    'Jenis Sampah',
    'Sampah sisa yang tidak bisa dikompos maupun didaur ulang.',
    'Popok sekali pakai, pembalut, puntung rokok.',
  ),
  DictionaryTerm(
    'Sampah Elektronik (E-Waste)',
    'Jenis Sampah',
    'Perangkat elektronik yang sudah tidak terpakai dan mengandung logam berat.',
    'Ponsel rusak, charger, kabel, headset.',
  ),
  DictionaryTerm(
    'Daur Ulang (Recycle)',
    'Proses',
    'Mengolah sampah menjadi bahan baku baru agar bisa dipakai lagi.',
    'Botol PET dilebur menjadi serat kain.',
  ),
  DictionaryTerm(
    'Guna Ulang (Reuse)',
    'Proses',
    'Memakai kembali barang tanpa mengolahnya, atau untuk fungsi lain.',
    'Toples bekas dipakai sebagai wadah bumbu.',
  ),
  DictionaryTerm(
    'Kurangi (Reduce)',
    'Proses',
    'Mengurangi timbulan sampah sejak awal, misalnya dengan tidak membeli yang tidak perlu.',
    'Membawa tas belanja dan tumbler sendiri.',
  ),
  DictionaryTerm(
    'Upcycle',
    'Proses',
    'Mengubah barang bekas menjadi produk baru yang nilainya lebih tinggi.',
    'Ban bekas dijadikan kursi atau pot tanaman.',
  ),
  DictionaryTerm(
    'Kompos',
    'Proses',
    'Pupuk alami hasil penguraian sampah organik oleh mikroorganisme.',
    'Sisa sayur dijadikan pupuk untuk tanaman.',
  ),
  DictionaryTerm(
    'Pemilahan Sampah',
    'Proses',
    'Memisahkan sampah berdasarkan jenisnya sejak dari sumber.',
    'Tempat sampah terpisah untuk organik dan anorganik.',
  ),
  DictionaryTerm(
    'Bank Sampah',
    'Istilah',
    'Tempat menabung sampah anorganik yang sudah dipilah dan ditukar dengan nilai uang.',
    'Menyetor botol dan kardus ke bank sampah RW.',
  ),
  DictionaryTerm(
    'TPS',
    'Istilah',
    'Tempat Penampungan Sementara, lokasi mengumpulkan sampah sebelum diangkut ke TPA.',
    'Bak sampah besar di ujung perumahan.',
  ),
  DictionaryTerm(
    'TPA',
    'Istilah',
    'Tempat Pemrosesan Akhir, lokasi akhir sampah diproses atau diurug.',
    'Lahan pembuangan akhir kota.',
  ),
  DictionaryTerm(
    'Zero Waste',
    'Istilah',
    'Gaya hidup atau prinsip yang bertujuan menghasilkan sampah sesedikit mungkin.',
    'Memakai sedotan stainless dan belanja tanpa kemasan.',
  ),
  DictionaryTerm(
    'Mikroplastik',
    'Istilah',
    'Serpihan plastik berukuran kurang dari 5 mm hasil pecahnya plastik yang lebih besar.',
    'Serpihan plastik di air laut dan tubuh ikan.',
  ),
  DictionaryTerm(
    'Jejak Karbon',
    'Istilah',
    'Total emisi gas rumah kaca yang dihasilkan dari suatu aktivitas atau produk.',
    'Membakar sampah menambah emisi CO₂.',
  ),
];

class DictionaryScreen extends StatefulWidget {
  const DictionaryScreen({super.key});

  @override
  State<DictionaryScreen> createState() => _DictionaryScreenState();
}

class _DictionaryScreenState extends State<DictionaryScreen> {
  final TextEditingController _search = TextEditingController();
  String _category = _categories.first;
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  List<DictionaryTerm> get _filtered {
    final q = _query.trim().toLowerCase();
    final list = _terms.where((t) {
      final matchCat = _category == 'Semua' || t.category == _category;
      final matchQuery = q.isEmpty ||
          t.term.toLowerCase().contains(q) ||
          t.meaning.toLowerCase().contains(q);
      return matchCat && matchQuery;
    }).toList();
    list.sort((a, b) => a.term.toLowerCase().compareTo(b.term.toLowerCase()));
    return list;
  }

  @override
  Widget build(BuildContext context) {
    final items = _filtered;

    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        backgroundColor: _bg,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: _ink),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'Kamus Sampah',
          style: TextStyle(
            color: _ink,
            fontSize: 20,
            fontWeight: FontWeight.bold,
          ),
        ),
        centerTitle: false,
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
            child: TextField(
              controller: _search,
              onChanged: (v) => setState(() => _query = v),
              decoration: InputDecoration(
                hintText: 'Cari istilah...',
                hintStyle: const TextStyle(color: _muted, fontSize: 14),
                prefixIcon: const Icon(Icons.search_rounded, color: _muted),
                suffixIcon: _query.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.close_rounded, color: _muted),
                        onPressed: () {
                          _search.clear();
                          setState(() => _query = '');
                        },
                      ),
                filled: true,
                fillColor: Colors.white,
                contentPadding: const EdgeInsets.symmetric(vertical: 0),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: const BorderSide(color: _line),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: const BorderSide(color: _line),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: const BorderSide(color: _green, width: 1.4),
                ),
              ),
            ),
          ),
          SizedBox(
            height: 38,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 20),
              itemCount: _categories.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (context, i) {
                final c = _categories[i];
                final selected = c == _category;
                return GestureDetector(
                  onTap: () => setState(() => _category = c),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: selected ? _green : Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: selected ? _green : _line),
                    ),
                    child: Text(
                      c,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: selected ? Colors.white : _ink,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: items.isEmpty
                ? const Center(
                    child: Padding(
                      padding: EdgeInsets.all(32),
                      child: Text(
                        'Istilah tidak ditemukan.',
                        style: TextStyle(color: _muted, fontSize: 14),
                      ),
                    ),
                  )
                : ListView.separated(
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
                    itemCount: items.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (context, i) => _TermCard(term: items[i]),
                  ),
          ),
        ],
      ),
    );
  }
}

class _TermCard extends StatelessWidget {
  final DictionaryTerm term;
  const _TermCard({required this.term});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  term.term,
                  style: const TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w800,
                    color: _ink,
                  ),
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: _mint,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  term.category,
                  style: const TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: _green,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            term.meaning,
            style: const TextStyle(fontSize: 13, height: 1.45, color: _ink),
          ),
          const SizedBox(height: 8),
          Text(
            'Contoh: ${term.example}',
            style: const TextStyle(
              fontSize: 12,
              height: 1.4,
              color: _muted,
              fontStyle: FontStyle.italic,
            ),
          ),
        ],
      ),
    );
  }
}
