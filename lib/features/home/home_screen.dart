import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../image_to_pdf/image_to_pdf_screen.dart';
import '../image_compressor/image_compressor_screen.dart';
import '../pdf_to_image/pdf_to_image_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        title: const Row(
          children: [
            Icon(
              Icons.description_outlined,
              color: AppTheme.primaryColor,
              size: 30,
            ),
            SizedBox(width: 10),
            Text('DocNexa', style: TextStyle(fontWeight: FontWeight.bold)),
          ],
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [AppTheme.darkGreen, AppTheme.primaryColor],
                ),
                borderRadius: BorderRadius.circular(24),
              ),
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.verified_user_outlined,
                    color: Colors.white,
                    size: 32,
                  ),
                  SizedBox(height: 16),
                  Text(
                    'Your everyday file tools',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 25,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  SizedBox(height: 8),
                  Text(
                    'Convert and compress files directly on your device.',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      height: 1.5,
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 28),

            const Text(
              'Tools',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
            ),

            const SizedBox(height: 16),

            // Image to PDF
            _toolCard(
              context,
              title: 'Image to PDF',
              description: 'Turn photos into PDF documents',
              icon: Icons.picture_as_pdf_outlined,
              color: const Color(0xFFDC2626),
              screen: const ImageToPdfScreen(),
            ),

            // Image Compressor
            _toolCard(
              context,
              title: 'Image Compressor',
              description: 'Reduce image file size',
              icon: Icons.compress,
              color: AppTheme.primaryColor,
              screen: const ImageCompressorScreen(),
            ),

            // PDF to Image
            _toolCard(
              context,
              title: 'PDF to Image',
              description: 'Convert pages or extract embedded images',
              icon: Icons.image_outlined,
              color: const Color(0xFF2563EB),
              screen: const PdfToImageScreen(),
            ),

            const SizedBox(height: 24),

            const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.lock_outline,
                  size: 16,
                  color: AppTheme.primaryColor,
                ),
                SizedBox(width: 6),
                Flexible(
                  child: Text(
                    'Designed for offline file processing',
                    style: TextStyle(fontSize: 12),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _toolCard(
    BuildContext context, {
    required String title,
    required String description,
    required IconData icon,
    required Color color,
    required Widget screen,
  }) {
    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: ListTile(
        contentPadding: const EdgeInsets.all(14),
        leading: Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: color, size: 26),
        ),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text(description),
        trailing: const Icon(Icons.chevron_right),
        onTap: () {
          Navigator.of(context)
              .push(MaterialPageRoute<void>(builder: (context) => screen));
        },
      ),
    );
  }
}
