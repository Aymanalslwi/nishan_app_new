import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../providers/theme_provider.dart';
import '../services/api_service.dart';
import '../utils/app_colors.dart';
import '../l10n/app_translations.dart';
import 'support_chat_screen.dart';

class SupportListScreen extends StatefulWidget {
  const SupportListScreen({super.key});

  @override
  State<SupportListScreen> createState() => _SupportListScreenState();
}

class _SupportListScreenState extends State<SupportListScreen> {
  List<dynamic> _tickets = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _fetchTickets();
  }

  Future<void> _fetchTickets() async {
    if (!mounted) return;
    setState(() => _isLoading = true);

    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    if (authProvider.isGuest || authProvider.user == null) {
      setState(() => _isLoading = false);
      return;
    }

    final response = await ApiService.supportTicketsList(token: authProvider.token);
    
    if (response['status'] == 'success' && mounted) {
      setState(() {
        _tickets = response['tickets'] as List;
        _isLoading = false;
      });
    } else {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _deleteTicket(int id) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(context.tr('delete_conversation')),
        content: Text(context.tr('delete_conversation_confirm')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(context.tr('cancel')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(context.tr('delete'), style: const TextStyle(color: Colors.red)),
          ),
        ],
      )
    );

    if (confirm != true) return;

    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    setState(() => _isLoading = true);
    final response = await ApiService.supportDeleteTicket(id, authProvider.token!);
    if (response['status'] == 'success') {
      _fetchTickets();
    } else {
      setState(() => _isLoading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.tr('failed_to_delete'))),
        );
      }
    }
  }

  void _showCreateTicketSheet(BuildContext context, bool isDark, Color primary) {
    String selectedType = 'Complaint';
    final TextEditingController subjectController = TextEditingController();
    bool isCreating = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (BuildContext context, StateSetter setModalState) {
          return Container(
            decoration: BoxDecoration(
              color: isDark ? AppColors.darkSurface : Colors.white,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            ),
            padding: EdgeInsets.only(
              bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
              top: 24,
              left: 24,
              right: 24,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.tr('new_conversation'),
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                  ),
                ),
                const SizedBox(height: 24),
                Row(
                  children: [
                    Expanded(
                      child: GestureDetector(
                        onTap: () => setModalState(() => selectedType = 'Complaint'),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          decoration: BoxDecoration(
                            color: selectedType == 'Complaint' 
                                ? Colors.red.withValues(alpha: 0.1) 
                                : (isDark ? AppColors.darkBg : Colors.grey.shade100),
                            border: Border.all(
                              color: selectedType == 'Complaint' ? Colors.red : Colors.transparent,
                              width: 2,
                            ),
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Column(
                            children: [
                              Icon(Icons.warning_amber_rounded, size: 32, color: selectedType == 'Complaint' ? Colors.red : Colors.grey),
                              const SizedBox(height: 8),
                              Text(context.tr('complaint'), style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: selectedType == 'Complaint' ? Colors.red : Colors.grey,
                              )),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: GestureDetector(
                        onTap: () => setModalState(() => selectedType = 'Suggestion'),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          decoration: BoxDecoration(
                            color: selectedType == 'Suggestion' 
                                ? Colors.blue.withValues(alpha: 0.1) 
                                : (isDark ? AppColors.darkBg : Colors.grey.shade100),
                            border: Border.all(
                              color: selectedType == 'Suggestion' ? Colors.blue : Colors.transparent,
                              width: 2,
                            ),
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Column(
                            children: [
                              Icon(Icons.lightbulb_outline_rounded, size: 32, color: selectedType == 'Suggestion' ? Colors.blue : Colors.grey),
                              const SizedBox(height: 8),
                              Text(context.tr('suggestion'), style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: selectedType == 'Suggestion' ? Colors.blue : Colors.grey,
                              )),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                TextField(
                  controller: subjectController,
                  style: TextStyle(color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary),
                  decoration: InputDecoration(
                    labelText: context.tr('conversation_subject'),
                    labelStyle: TextStyle(color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted),
                    filled: true,
                    fillColor: isDark ? AppColors.darkBg : Colors.grey.shade100,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  height: 56,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: primary,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      elevation: 0,
                    ),
                    onPressed: isCreating ? null : () async {
                      final subject = subjectController.text.trim();
                      if (subject.isEmpty) return;

                      setModalState(() => isCreating = true);
                      
                      final authProvider = Provider.of<AuthProvider>(this.context, listen: false);
                      final response = await ApiService.supportCreateTicket(
                        subject, 
                        selectedType, 
                        token: authProvider.token
                      );
                      
                      if (response['status'] == 'success') {
                        Navigator.pop(ctx);
                        _fetchTickets();
                        
                        // Navigate to the new chat
                        Navigator.push(
                          this.context,
                          MaterialPageRoute(
                            builder: (_) => SupportChatScreen(
                              ticketId: response['ticket_id'],
                              ticketSubject: response['subject'],
                            ),
                          ),
                        ).then((_) => _fetchTickets());
                      } else {
                        setModalState(() => isCreating = false);
                        ScaffoldMessenger.of(this.context).showSnackBar(
                          SnackBar(content: Text(context.tr('failed_to_create'))),
                        );
                      }
                    },
                    child: isCreating
                        ? const CircularProgressIndicator(color: Colors.white)
                        : Text(context.tr('start_conversation'), style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
                  ),
                ),
              ],
            ),
          );
        }
      )
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Provider.of<ThemeProvider>(context).isDark;
    final primary = isDark ? const Color(0xFF3B82F6) : AppColors.royalBlue;
    final bgColor = isDark ? AppColors.darkBg : AppColors.lightBg;
    final surfaceColor = isDark ? AppColors.darkSurface : Colors.white;

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: surfaceColor,
        elevation: 0,
        centerTitle: true,
        title: Text(
          context.tr('technical_support'),
          style: TextStyle(
            color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
            fontWeight: FontWeight.bold,
            fontSize: 18,
          ),
        ),
        iconTheme: IconThemeData(
          color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _showCreateTicketSheet(context, isDark, primary),
        backgroundColor: const Color(0xFFD4AF37),
        child: const Icon(Icons.add, color: Colors.white, size: 32),
      ),
      body: _isLoading 
          ? Center(child: CircularProgressIndicator(color: primary))
          : _tickets.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.support_agent_rounded, size: 80, color: isDark ? AppColors.darkTextMuted.withValues(alpha: 0.5) : Colors.grey.shade300),
                      const SizedBox(height: 16),
                      Text(
                        context.tr('no_conversations'),
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        context.tr('start_new_conversation_hint'),
                        style: TextStyle(
                          color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                        ),
                      ),
                    ],
                  ),
                )
              : Column(
                  children: [
                    if (_tickets.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 16, bottom: 8),
                        child: Text(
                          context.tr('long_press_to_delete'),
                          style: TextStyle(
                            color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    Expanded(
                      child: RefreshIndicator(
                        onRefresh: _fetchTickets,
                        color: primary,
                        child: ListView.builder(
                          padding: const EdgeInsets.only(left: 16, right: 16, bottom: 100),
                    itemCount: _tickets.length,
                    itemBuilder: (context, index) {
                      final ticket = _tickets[index];
                      final isComplaint = ticket['ticket_type'] == 'Complaint';
                      
                      final accentColor = isComplaint ? Colors.red : Colors.blue;
                      final cardBgColor = isDark 
                          ? accentColor.withValues(alpha: 0.1) 
                          : accentColor.withValues(alpha: 0.05);
                      
                      return Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        decoration: BoxDecoration(
                          color: cardBgColor,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: accentColor.withValues(alpha: 0.2),
                            width: 1,
                          ),
                        ),
                        child: Material(
                          color: Colors.transparent,
                          child: InkWell(
                            borderRadius: BorderRadius.circular(16),
                            onLongPress: () => _deleteTicket(ticket['id']),
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => SupportChatScreen(
                                    ticketId: ticket['id'],
                                    ticketSubject: ticket['subject'],
                                  ),
                                ),
                              ).then((_) => _fetchTickets());
                            },
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      // Icon
                                      Container(
                                        padding: const EdgeInsets.all(10),
                                        decoration: BoxDecoration(
                                          color: accentColor.withValues(alpha: 0.15),
                                          shape: BoxShape.circle,
                                        ),
                                        child: Icon(
                                          isComplaint ? Icons.warning_amber_rounded : Icons.lightbulb_outline_rounded,
                                          color: accentColor,
                                          size: 20,
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      // Content
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Row(
                                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                              children: [
                                                Expanded(
                                                  child: Text(
                                                    ticket['subject'],
                                                    style: TextStyle(
                                                      color: isDark ? Colors.white : Colors.black87,
                                                      fontWeight: FontWeight.bold,
                                                      fontSize: 16,
                                                    ),
                                                    maxLines: 1,
                                                    overflow: TextOverflow.ellipsis,
                                                  ),
                                                ),
                                                Text(
                                                  _getRelativeTime(ticket['last_message_time'] ?? ticket['created_at']),
                                                  style: TextStyle(
                                                    color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                                                    fontSize: 11,
                                                  ),
                                                ),
                                              ],
                                            ),
                                            const SizedBox(height: 6),
                                            Row(
                                              children: [
                                                Expanded(
                                                  child: Text(
                                                    ticket['last_message'],
                                                    style: TextStyle(
                                                      color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                                                      fontSize: 13,
                                                    ),
                                                    maxLines: 1,
                                                    overflow: TextOverflow.ellipsis,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ],
          ),
    );
  }

  String _getRelativeTime(String isoString) {
    try {
      final date = DateTime.parse(isoString).toLocal();
      final now = DateTime.now();
      final difference = now.difference(date);

      if (difference.inDays == 0) {
        if (difference.inHours > 0) {
          return 'منذ ${difference.inHours} ساعة';
        } else if (difference.inMinutes > 0) {
          return 'منذ ${difference.inMinutes} دقيقة';
        } else {
          return 'الآن';
        }
      } else if (difference.inDays == 1) {
        return 'أمس';
      } else if (difference.inDays < 7) {
        return 'منذ ${difference.inDays} أيام';
      } else {
        return "${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}";
      }
    } catch (e) {
      return '';
    }
  }
}
