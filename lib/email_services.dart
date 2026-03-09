import 'package:mailer/mailer.dart';
import 'package:mailer/smtp_server.dart';

class EmailService {
  // Using your updated credentials
  static const String _senderEmail = 'autobitofficial.ph@gmail.com'; 
  static const String _appPassword = 'xezfkmenqykxvrdm'; 

  static Future<bool> sendOTP(String recipientEmail, String otp) async {
    final smtpServer = gmail(_senderEmail, _appPassword);

    final message = Message()
      ..from = const Address(_senderEmail, 'HELIO SECURITY')
      ..recipients.add(recipientEmail)
      ..subject = 'Access Recovery Code: $otp'
      ..html = """
        <div style="font-family: 'Segoe UI', Tahoma, Geneva, Verdana, sans-serif; text-align: center; background-color: #0A0E21; padding: 30px; border-radius: 15px; border: 2px solid #00E5FF;">
          <h2 style="color: #00E5FF; letter-spacing: 3px;">🛡️ HELIO RECOVERY</h2>
          <p style="color: #ffffff;">Guardian, a password recovery request was initiated. Use the secure code below:</p>
          <div style="background-color: #161B33; padding: 20px; display: inline-block; border-radius: 10px; border: 1px solid #00E5FF;">
            <h1 style="font-size: 40px; letter-spacing: 10px; color: #00E5FF; margin: 0;">$otp</h1>
          </div>
          <p style="color: #888888; margin-top: 20px;">If you did not request this, please secure your terminal immediately.</p>
        </div>
      """;

    try {
      await send(message, smtpServer);
      return true;
    } catch (e) {
      print("SMTP Error: $e");
      return false;
    }
  }
}