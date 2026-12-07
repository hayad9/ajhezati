import 'package:flutter/material.dart';

import '../core/app_strings.dart';
import '../core/constants.dart';
import '../core/database_helper.dart';

class StatisticsPage extends StatefulWidget {
  const StatisticsPage({super.key});

  @override
  State<StatisticsPage> createState() => _StatisticsPageState();
}

class _StatisticsPageState extends State<StatisticsPage> {
  String _dimension = 'all';

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: DropdownButtonFormField<String>(
            value: _dimension,
            decoration: InputDecoration(
              labelText: tr(context, 'statistics'),
            ),
            items: [
              DropdownMenuItem(
                value: 'all',
                child: Text(tr(context, 'all')),
              ),
              DropdownMenuItem(
                value: 'type',
                child: Text(tr(context, 'byType')),
              ),
              DropdownMenuItem(
                value: 'model',
                child: Text(tr(context, 'byModel')),
              ),
              DropdownMenuItem(
                value: 'room',
                child: Text(tr(context, 'byRoom')),
              ),
              DropdownMenuItem(
                value: 'status',
                child: Text(tr(context, 'byStatus')),
              ),
            ],
            onChanged: (value) {
              if (value != null) {
                setState(() => _dimension = value);
              }
            },
          ),
        ),
        Expanded(
          child: FutureBuilder<List<Map<String, Object?>>>(
            future: DatabaseHelper.instance.getStatistics(
              _dimension,
            ),
            builder: (context, snapshot) {
              if (!snapshot.hasData) {
                return const Center(
                  child: CircularProgressIndicator(),
                );
              }

              final rows = snapshot.data!;

              return RefreshIndicator(
                onRefresh: () async {
                  setState(() {});
                },
                child: ListView.builder(
                  padding: const EdgeInsets.all(12),
                  itemCount: rows.length,
                  itemBuilder: (context, index) {
                    final row = rows[index];
                    String label = '${row['label']}';

                    if (_dimension == 'all') {
                      label = tr(context, 'totalDevices');
                    }

                    if (_dimension == 'status') {
                      label = statusText(context, label);
                    }

                    return Card(
                      child: ListTile(
                        leading: const CircleAvatar(
                          child: Icon(Icons.devices_other),
                        ),
                        title: Text(label),
                        trailing: Text(
                          '${row['total']}',
                          style: Theme.of(context)
                              .textTheme
                              .headlineSmall,
                        ),
                      ),
                    );
                  },
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}