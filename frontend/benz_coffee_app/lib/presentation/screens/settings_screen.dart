import 'package:flutter/material.dart';
import '../../data/repositories/mock_repository.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});
  @override State<SettingsScreen> createState() => _SettingsScreenState();
}
class _SettingsScreenState extends State<SettingsScreen> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController cafe, phone, address, email;
  late bool archive, allowOverride;
  @override void initState() {super.initState(); final s = MockDataHub.instance.getSettings();
    cafe = TextEditingController(text:s.cafeName);phone = TextEditingController(text:s.phone);
    address = TextEditingController(text:s.address);email = TextEditingController(text:s.email);
    archive = s.autoArchiveOldRecipes;allowOverride = s.allowProductionOverride;
  }
  @override void dispose() {for (final c in [cafe,phone,address,email]) {c.dispose();}super.dispose();}
  void _save() {
    if (!_form.currentState!.validate()) return;
    final s = MockDataHub.instance.getSettings();
    s.cafeName = cafe.text.trim();s.phone = phone.text.trim();s.address = address.text.trim();s.email = email.text.trim();
    s.autoArchiveOldRecipes = archive;s.allowProductionOverride = allowOverride;
    MockDataHub.instance.updateSettings();
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Settings saved for this session.')));
  }
  @override Widget build(BuildContext context) => SingleChildScrollView(child: Form(key:_form,child:Column(crossAxisAlignment: CrossAxisAlignment.start,children:[
    const Text('Manage preferences for BENZ Coffee',style:TextStyle(fontSize:17,fontWeight:FontWeight.w500)),const SizedBox(height:18),
    Card(color:Colors.white,child:Padding(padding:const EdgeInsets.all(24),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      const Text('Business Preferences',style:TextStyle(fontSize:20,fontWeight:FontWeight.bold)),
      SwitchListTile(title:const Text('Auto archive old recipes'),subtitle:const Text('Preference stored for future archive scheduling.'),value:archive,onChanged:(v)=>setState(()=>archive=v)),
    ]))),const SizedBox(height:14),
    Card(color:Colors.white,child:const Padding(padding:EdgeInsets.all(20),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Text('Security',style:TextStyle(fontSize:20,fontWeight:FontWeight.bold)),SizedBox(height:8),
      Text('Use Forgot passcode on the login screen to reset the 4-digit demo PIN. Production authentication must be server-backed.'),
    ]))),const SizedBox(height:14),
    FilledButton.icon(onPressed:_save,icon:const Icon(Icons.save_outlined),label:const Text('Save Settings')),
  ])));
}
