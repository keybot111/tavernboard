# Draf Submisi DoraHacks — Tavern Board (Gnome Tavern)

**Status draf — BELUM di-submit. Repo GitHub sedang dibuat via browser; isi link repo begitu jadi.**

## Data submisi

- **Hackathon:** Gnome Tavern Hackathon (Gno.land)
- **Nama proyek:** Tavern Board
- **Deadline:** 18 Des 2026 08:00 WIB. Penilaian 18–22 Des, finalis 22 Des, demo final 24 Des, pemenang 24 Des.
- **Repo:** (isi setelah repo `tavernboard` jadi dan diisi)
- **Demo video:** sertakan link video demo dalam submisi (YouTube/Loom; mp4 di repo ini hanya sumber)
- **Live:** https://onyx.testnets.gno.land/r/g1vcx5jucedrvyr8wr9u5y69zw5eq6u779k54stc/tavernboard

## Syarat form (recon 29 Nov 2026, dari halaman detail + Terms)

- BUIDL wajib berisi: 1. Summary; 2. Motivation; 3. Design and Architecture (Realm + kode, modul kunci, keputusan desain); 4. How to Use/Run (perintah CLI + prasyarat, lokal/testnet); 5. Links (repo GitHub, kontrak ter-deploy, video demo).
- Realm di-deploy di Gno.land (testnet atau mainnet; mainnet "highly recommended" — kita testnet, masih memenuhi syarat). Proyek harus dibuat selama hackathon; ≥80% pekerjaan dibuat selama hackathon. Repo GitHub publik.
- Alamat wallet Gno.land + KYC HANYA diminta dari pemenang (untuk pembayaran hadiah).
- **Kriteria (Terms §4, bobot eksplisit):** Technical 40%, User appeal 20%, Creativity 20%, Documentation & demo 20%. Tiap juri memberi skor 1–5; skor akhir = rata-rata. Retained: 16 proyek dengan rata-rata ≥3,5; finalis: 5 teratas dengan rata-rata ≥4,5.
- **Hadiah (dibayar GNOT):** 1st $10.000, 2nd $7.000, 3rd $5.000, 4th–5th $2.500, 6th–10th $1.500, 11th–16th $500; plus "The Best AI Application" $2.500.

## Deskripsi (untuk form)

Tavern Board adalah papan tugas escrow di Gno.land testnet (Onyx): poster mengunci hadiah GNOT saat memposting tugas, worker mengklaim dan mengirim bukti, poster menyetujui — dana hanya bergerak bila tugas disetujui, atau kembali penuh bila dibatalkan/kedaluwarsa. Realm ditulis dalam Gno murni (461 baris + 227 baris render), dengan state machine 6 status, pola CEI (checks-effects-interactions), dan invariant `terkunci + terbayar + ter-refund == terdeposit` yang dihitung dua cara independen.

Sudah dibuktikan live di testnet: deploy realm, Task 1 (5 GNOT) dibayar penuh ke worker, Task 2 (2 GNOT) dibatalkan dengan refund penuh, dan halaman stats menampilkan "Invariant holds: PASS". Semua transaksi tercatat di VERIFICATION.md §3 dengan tx hash.

Batasan yang dinyatakan jujur: poster adalah penilai bukti (tidak ada juri otomatis), deadline berbasis tinggi blok, tanpa milestone bertahap.

## Checklist sebelum submit

- [ ] Repo `tavernboard` dibuat, kode di-push
- [ ] Demo video diunggah ke YouTube/Loom (link video)
- [ ] README + docs/ARCHITECTURE.md + docs/DEMO-SCRIPT.md + VERIFICATION.md di repo (pastikan isinya mencakup 5 bagian BUIDL: Summary, Motivation, Design, How to Use/Run, Links)
- [ ] User review draf ini
