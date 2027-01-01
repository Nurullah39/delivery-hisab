# ডেলিভারি হিসাব — Flutter অ্যাপ

বাংলা, অফলাইন-প্রথম হিসাবের অ্যাপ। সব তথ্য ফোনের SQLite ডেটাবেসে থাকে।

## বিল্ড (কম্পিউটার ছাড়া)
এই ফোল্ডারটা GitHub রিপোজিটরির মূল (root) করে তুললেই
`.github/workflows/build-apk.yml` ক্লাউডে APK বানিয়ে দেবে
(Actions ট্যাব থেকে `delivery-hisab-apk` artifact ডাউনলোড)।
`android/` ফোল্ডার না থাকলে workflow নিজে `flutter create` করে
`tool/patch_android.py` দিয়ে নোটিফিকেশন/ফিঙ্গারপ্রিন্টের সেটিং বসায়।

## নাম ও applicationId
নাম **Delivery Hisab (ডেলিভারি হিসাব)**, ব্যবহারকারী বেছেছেন
১ জানুয়ারি ২০২৭। applicationId `com.ordernao.deliveryhisab`
(workflow-র `flutter create` ও `tool/patch_android.py` দিয়ে বসে;
Android label-ও সেখান থেকে "ডেলিভারি হিসাব" হয়)।
applicationId Play Store-এ প্রকাশের পর বদলানো যায় না।

## সতর্কতা
- Play Store-এর জন্য নিজের keystore দিয়ে signed AAB লাগবে;
  keystore হারালে আপডেট দেওয়া যাবে না, নিরাপদে রাখুন।
- PIN ব্যবহারকারীর নিজের; কোডে কোনো হার্ডকোডেড পিন নেই।
- ক্লাউড সিঙ্ক এই সংস্করণে নেই; JSON ব্যাকআপ নিয়মিত রাখুন।
